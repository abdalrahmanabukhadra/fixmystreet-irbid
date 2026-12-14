package FixMyStreet::Irbid::Performance;

=head1 NAME

FixMyStreet::Irbid::Performance - how well the Irbid pilot's reports are handled

=head1 SYNOPSIS

    my $perf = FixMyStreet::Irbid::Performance->new(
        cobrand => $cobrand, start => '2026-11-01', end => '2026-11-30',
    );
    my $rows = $perf->reports;   # one hashref per report
    my $sum  = $perf->summary;   # totals, per category, per body, per channel

=head1 DESCRIPTION

Covers every report made on the Irbid site and received in the date range,
whichever body it is now with (core's dashboard only counts reports still
with the viewer's own body, so reports passed to Yarmouk Water Company and
the others would drop out).

For each report:

=over 4

=item * B<first response>: the first update by anyone that changed its state;

=item * B<fixed>: the first time it was marked fixed (by staff, or by the
reporter in an update or the questionnaire);

=item * B<within limit>: fixed within its category's time limit
(C<irbid_sla_hours>), counted in calendar hours from when it was received;

=item * B<overdue>: still open and past its time limit now;

=item * B<reopened>: put back into an open state after being marked fixed.

=back

Rejected means one of the "closed" states other than plain "closed"
(duplicate, not responsible, unable to fix, insufficient information).

=cut

use v5.14;
use warnings;

use DateTime;
use DateTime::Format::Pg;
use List::Util qw(sum0);
use FixMyStreet;
use FixMyStreet::DB;

sub new {
    my ($class, %args) = @_;
    my $self = bless { %args }, $class;
    my $tz = FixMyStreet->local_time_zone;
    $self->{now} ||= DateTime->now(time_zone => $tz);
    $self->{end} ||= $self->{now}->ymd;
    $self->{start} ||= $self->{now}->clone->subtract(days => 29)->ymd;
    return $self;
}

sub cobrand { $_[0]{cobrand} }
sub start { $_[0]{start} }
sub end { $_[0]{end} }

sub _range {
    my $self = shift;
    my $tz = FixMyStreet->local_time_zone;
    my ($sy, $sm, $sd) = split /-/, $self->start;
    my ($ey, $em, $ed) = split /-/, $self->end;
    my $from = DateTime->new(year => $sy, month => $sm, day => $sd, time_zone => $tz);
    my $to = DateTime->new(year => $ey, month => $em, day => $ed, time_zone => $tz)->add(days => 1);
    my $f = FixMyStreet::DB->schema->storage->datetime_parser;
    return { '>=', $f->format_datetime($from), '<', $f->format_datetime($to) };
}

sub problems_rs {
    my $self = shift;
    return FixMyStreet::DB->resultset('Problem')->search({
        'me.cobrand' => $self->cobrand->moniker,
        'me.state' => [ FixMyStreet::DB::Result::Problem->visible_states ],
        'me.confirmed' => $self->_range,
    }, {
        order_by => [ 'me.confirmed', 'me.id' ],
    });
}

# Channel a report came in by: staff entered it for someone who phoned or
# came in person (FixMyStreet::Cobrand::Irbid::report_new_munge_before_insert),
# or the resident used the website.
sub channel {
    my ($self, $p) = @_;
    my $service = $p->service || '';
    return 'phone' if $service eq 'phone';
    return 'in_person' if $service eq 'in person';
    return 'web';
}

sub _hours { my ($from, $to) = @_; return undef unless $from && $to; return ($to->epoch - $from->epoch) / 3600 }

sub reports {
    my $self = shift;
    return $self->{reports} if $self->{reports};

    my $fixed = FixMyStreet::DB::Result::Problem->fixed_states;
    my $closed = FixMyStreet::DB::Result::Problem->closed_states;
    my %open = map { $_ => 1 } FixMyStreet::DB::Result::Problem->open_states;
    my $cobrand = $self->cobrand;
    my %bodies = map { $_->id => $_ } FixMyStreet::DB->resultset('Body')->search({ cobrand => $cobrand->moniker })->all;
    my $states = FixMyStreet::DB->resultset('State');

    my @rows;
    my $rs = $self->problems_rs;
    while (my $p = $rs->next) {
        my $received = $p->confirmed;
        my (%r, $was_fixed);
        my @updates = $p->comments->search({ state => 'confirmed' }, { order_by => [ 'confirmed', 'id' ] })->all;
        foreach my $u (@updates) {
            my $state = $u->problem_state || ($u->mark_fixed ? 'fixed - user' : '');
            next if !$state || $state eq 'confirmed' && !$was_fixed;
            $r{first_response} //= $u->confirmed;
            if ($fixed->{$state}) {
                $r{fixed} //= $u->confirmed;
                $was_fixed = 1;
            } elsif ($was_fixed && $open{$state}) {
                $r{reopened} = 1;
                $was_fixed = 0;
            }
            $r{closed} = $u->confirmed if $closed->{$state};
        }
        foreach my $q ($p->questionnaires->search({ whenanswered => { '!=', undef } })->all) {
            my $state = $q->new_state || '';
            $r{fixed} = $q->whenanswered if $fixed->{$state} && (!$r{fixed} || $q->whenanswered < $r{fixed});
            $r{reopened} = 1 if $fixed->{ $q->old_state || '' } && $open{$state};
        }

        my $contact = $p->contact;
        my $key = ($contact && $contact->get_extra_metadata('irbid_category_key')) || $p->category;
        my $sla = $cobrand->sla_hours($p);
        my $to_fix = _hours($received, $r{fixed});
        my $age = _hours($received, $self->{now});
        my ($body_id) = @{ $p->bodies_str_ids };
        my $state = $p->state;
        push @rows, {
            report => $p,
            id => $p->id,
            title => $p->title,
            category => $p->category,
            category_key => $key,
            category_display => $p->category_display,
            body => $body_id && $bodies{$body_id} ? $bodies{$body_id}->name : '',
            channel => $self->channel($p),
            state => $state,
            state_display => $states->display($state),
            received => $received,
            first_response => $r{first_response},
            fixed => $r{fixed},
            closed => $r{closed},
            sla_hours => $sla,
            hours_to_respond => _hours($received, $r{first_response}),
            hours_to_fix => $to_fix,
            within_limit => (defined $to_fix && $sla) ? ($to_fix <= $sla ? 1 : 0) : undef,
            is_open => $open{$state} ? 1 : 0,
            is_fixed => $fixed->{$state} ? 1 : 0,
            is_rejected => ($closed->{$state} && $state ne 'closed') ? 1 : 0,
            is_closed => $state eq 'closed' ? 1 : 0,
            overdue => ($open{$state} && $sla && $age > $sla) ? 1 : 0,
            reopened => $r{reopened} ? 1 : 0,
            seen_too => $p->interest_count || 0,
            url => $cobrand->base_url_for_report($p) . $p->url,
        };
    }
    return $self->{reports} = \@rows;
}

sub _median {
    my @v = sort { $a <=> $b } grep { defined } @_;
    return undef unless @v;
    my $m = int(@v / 2);
    return @v % 2 ? $v[$m] : ($v[$m-1] + $v[$m]) / 2;
}

sub _stats {
    my @r = @_;
    my @fixed = grep { defined $_->{hours_to_fix} } @r;
    my @judged = grep { defined $_->{within_limit} } @r;
    my $within = sum0 map { $_->{within_limit} } @judged;
    return {
        received => scalar @r,
        open => scalar(grep { $_->{is_open} } @r),
        overdue => scalar(grep { $_->{overdue} } @r),
        fixed => scalar @fixed,
        rejected => scalar(grep { $_->{is_rejected} } @r),
        closed => scalar(grep { $_->{is_closed} } @r),
        reopened => scalar(grep { $_->{reopened} } @r),
        seen_too => sum0(map { $_->{seen_too} } @r),
        within_limit => $within,
        within_limit_pct => @judged ? int(100 * $within / @judged + 0.5) : undef,
        median_hours_to_fix => _median(map { $_->{hours_to_fix} } @fixed),
        median_hours_to_respond => _median(map { $_->{hours_to_respond} } @r),
    };
}

sub summary {
    my $self = shift;
    my @r = @{ $self->reports };

    # Categories are grouped by their irbid_category_key, so "Potholes" and
    # "Potholes (Public Works)" count together. The name and time limit shown
    # are those of the municipality's own category.
    my (%by_cat, %cat_name, %sla, %by_body, %by_channel);
    my $gim = $self->cobrand->body;
    my @contacts = FixMyStreet::DB->resultset('Contact')->search({
        'body.cobrand' => $self->cobrand->moniker, 'me.state' => [ 'confirmed', 'unconfirmed', 'inactive' ],
    }, { join => 'body', order_by => [ 'me.body_id', 'me.category' ] })->all;
    foreach (sort { ($gim && $b->body_id == $gim->id) <=> ($gim && $a->body_id == $gim->id) } @contacts) {
        my $key = $_->get_extra_metadata('irbid_category_key') || $_->category;
        $cat_name{$key} //= $_->category_display;
        $sla{$key} //= $_->get_extra_metadata('irbid_sla_hours');
        $by_cat{$key} ||= [];
    }
    foreach (@r) {
        push @{ $by_cat{ $_->{category_key} } }, $_;
        $cat_name{ $_->{category_key} } //= $_->{category_display};
        push @{ $by_body{ $_->{body} } }, $_;
        push @{ $by_channel{ $_->{channel} } }, $_;
    }

    return {
        total => _stats(@r),
        categories => [ map { {
            key => $_, name => $cat_name{$_}, sla_hours => $sla{$_}, %{ _stats(@{ $by_cat{$_} }) },
        } } sort { $cat_name{$a} cmp $cat_name{$b} } keys %by_cat ],
        bodies => [ map { { name => $_, received => scalar @{ $by_body{$_} } } }
            sort { @{ $by_body{$b} } <=> @{ $by_body{$a} } } keys %by_body ],
        channels => { map { $_ => scalar @{ $by_channel{$_} } } keys %by_channel },
    };
}

1;
