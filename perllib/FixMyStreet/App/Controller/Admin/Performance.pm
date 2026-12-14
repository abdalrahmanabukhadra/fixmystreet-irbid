package FixMyStreet::App::Controller::Admin::Performance;
use Moose;
use namespace::autoclean;

BEGIN { extends 'Catalyst::Controller'; }

use DateTime;
use Text::CSV;
use FixMyStreet::Irbid::Performance;

=head1 NAME

FixMyStreet::App::Controller::Admin::Performance - Irbid pilot performance

=head1 DESCRIPTION

C</admin/performance>: how many reports came in over a date range, how many
were fixed within their category's time limit, how long fixes took, and
what is overdue now, for all the pilot's reports whichever body they are
with (see L<FixMyStreet::Irbid::Performance>).

C<?format=csv> downloads one row per report; C<?print=1> is a one-page
summary for printing or saving as PDF, in the page's language.

Needs the C<view_dashboard> permission (C<user_can_view_performance>).

=cut

sub auto : Private {
    my ( $self, $c ) = @_;
    $c->detach('/page_error_404_not_found', []) unless $c->cobrand->can('user_can_view_performance');
    $c->detach('/page_error_403_access_denied', []) unless $c->cobrand->user_can_view_performance;
}

sub index : Path : Args(0) {
    my ( $self, $c ) = @_;

    my $tz = FixMyStreet->local_time_zone;
    my $today = DateTime->now(time_zone => $tz)->truncate(to => 'day');

    my %presets = (
        last30 => [ $today->clone->subtract(days => 29), $today ],
        this_month => [ $today->clone->truncate(to => 'month'), $today ],
        last_month => [ $today->clone->truncate(to => 'month')->subtract(months => 1),
                        $today->clone->truncate(to => 'month')->subtract(days => 1) ],
        this_year => [ $today->clone->truncate(to => 'year'), $today ],
    );
    my ($start, $end);
    if (my $p = $presets{ $c->get_param('period') || '' }) {
        ($start, $end) = map { $_->ymd } @$p;
        $c->stash->{period} = $c->get_param('period');
    } else {
        $start = _date($c->get_param('start_date')) || $presets{last30}[0]->ymd;
        $end = _date($c->get_param('end_date')) || $today->ymd;
        ($start, $end) = ($end, $start) if $start gt $end;
        $c->stash->{period} = 'last30' unless $c->get_param('start_date') || $c->get_param('end_date');
    }

    my $perf = FixMyStreet::Irbid::Performance->new(
        cobrand => $c->cobrand, start => $start, end => $end,
    );
    $c->stash->{start_date} = $start;
    $c->stash->{end_date} = $end;
    $c->stash->{presets} = [ qw(last30 this_month last_month this_year) ];

    if (($c->get_param('format') || '') eq 'csv') {
        return $c->forward('csv', [ $perf ]);
    }

    $c->stash->{summary} = $perf->summary;
    $c->stash->{overdue} = [ grep { $_->{overdue} } @{ $perf->reports } ];
    $c->stash->{generated} = DateTime->now(time_zone => $tz);
    $c->stash->{body_name} = $c->cobrand->body ? $c->cobrand->body->name : '';
    $c->stash->{template} = $c->get_param('print')
        ? 'admin/performance/print.html' : 'admin/performance/index.html';
}

sub _date {
    my $d = shift or return;
    return unless $d =~ /^(\d{4})-(\d\d)-(\d\d)$/;
    return eval { DateTime->new(year => $1, month => $2, day => $3); $d };
}

sub csv : Private {
    my ( $self, $c, $perf ) = @_;

    my $yes = _('Yes');
    my $no = _('No');
    my %channel = (web => _('Website'), phone => _('Phone call'), in_person => _('In person'));
    my $dt = sub { my $d = shift; $d ? $d->strftime('%Y-%m-%d %H:%M') : '' };
    my $num = sub { my $n = shift; defined $n ? sprintf('%.1f', $n) : '' };
    my $flag = sub { my $v = shift; defined $v ? ($v ? $yes : $no) : '' };

    my @columns = (
        [ _('Report ID') => sub { $_[0]{id} } ],
        [ _('Title') => sub { $_[0]{title} } ],
        [ _('Category') => sub { $_[0]{category_display} } ],
        [ _('Body') => sub { $_[0]{body} } ],
        [ _('How it was reported') => sub { $channel{ $_[0]{channel} } } ],
        [ _('Status') => sub { $_[0]{state_display} } ],
        [ _('Received') => sub { $dt->($_[0]{received}) } ],
        [ _('First response') => sub { $dt->($_[0]{first_response}) } ],
        [ _('Fixed') => sub { $dt->($_[0]{fixed}) } ],
        [ _('Closed') => sub { $dt->($_[0]{closed}) } ],
        [ _('Time limit (hours)') => sub { $_[0]{sla_hours} // '' } ],
        [ _('Hours to first response') => sub { $num->($_[0]{hours_to_respond}) } ],
        [ _('Hours to fix') => sub { $num->($_[0]{hours_to_fix}) } ],
        [ _('Fixed within time limit') => sub { $flag->($_[0]{within_limit}) } ],
        [ _('Overdue now') => sub { $flag->($_[0]{overdue}) } ],
        [ _('Reopened') => sub { $flag->($_[0]{reopened}) } ],
        [ _('“I see it too”') => sub { $_[0]{seen_too} } ],
        [ _('Report URL') => sub { $_[0]{url} } ],
    );

    my $csv = Text::CSV->new({ binary => 1, eol => "\r\n" });
    my $out = "\x{FEFF}"; # so spreadsheet programs read the Arabic as UTF-8
    $csv->combine(map { $_->[0] } @columns);
    $out .= $csv->string;
    foreach my $r (@{ $perf->reports }) {
        $csv->combine(map { $_->[1]->($r) } @columns);
        $out .= $csv->string;
    }

    my $filename = sprintf('irbid-reports-%s-to-%s.csv', $perf->start, $perf->end);
    $c->res->content_type('text/csv; charset=utf-8');
    $c->res->header('Content-Disposition' => "attachment; filename=\"$filename\"");
    $c->res->body($out);
}

__PACKAGE__->meta->make_immutable;

1;
