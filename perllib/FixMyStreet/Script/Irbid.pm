package FixMyStreet::Script::Irbid;

=head1 NAME

FixMyStreet::Script::Irbid - the Irbid pilot's hourly workflow job

=head1 SYNOPSIS

    bin/irbid/workflow --verbose           # dry run: say what would happen
    bin/irbid/workflow --commit            # do it (hourly from cron)

=head1 DESCRIPTION

Four steps, each safe to run again (nothing is sent twice):

=over 4

=item * B<Overdue>: an open report older than its category's time limit
(C<irbid_sla_hours>, calendar hours from when it was received) goes into
one email to the municipality's B<Coordinator> role users.

=item * B<Escalation>: once a report has been open for the time limit
times C<irbid_escalation_factor> (1.5), it goes into one email to the
B<Supervisor> role users.

=item * B<Questionnaire on fix>: when staff mark a report fixed, the
reporter is sent core's questionnaire ("has it been fixed?") straight
away, instead of core's four weeks after sending. Answering "no" reopens
the report (core behaviour).

=item * B<Auto-close>: a report still fixed C<irbid_autoclose_days> (14)
days after it was fixed is closed, with a public update from the
municipality.

=back

The role names can be changed with the C<irbid_overdue_role> and
C<irbid_escalation_role> settings (see L<FixMyStreet::Cobrand::Irbid>).

=cut

use v5.14;
use warnings;

use DateTime;
use Utils;
use FixMyStreet;
use FixMyStreet::DB;
use FixMyStreet::Email;
use FixMyStreet::Cobrand;

sub new {
    my ($class, %args) = @_;
    my $self = bless {
        commit => 0, verbose => 0, nomail => 0,
        now => DateTime->now( time_zone => FixMyStreet->local_time_zone ),
        %args,
    }, $class;
    $self->{cobrand} ||= FixMyStreet::Cobrand->get_class_for_moniker('irbid')->new;
    return $self;
}

sub cobrand { $_[0]{cobrand} }
sub now { $_[0]{now}->clone }

# For comparing with timestamp columns in a search.
sub db_time {
    my ($self, $dt) = @_;
    return FixMyStreet::DB->schema->storage->datetime_parser->format_datetime($dt);
}

sub say_v { my $self = shift; say @_ if $self->{verbose} || !$self->{commit}; }

sub run {
    my $self = shift;
    $self->say_v('DRY RUN: nothing is sent or saved (use --commit)') unless $self->{commit};
    $self->deadlines;
    $self->questionnaires;
    $self->autoclose;
}

# Reports made on this site, in its bodies.
sub problems {
    my $self = shift;
    return FixMyStreet::DB->resultset('Problem')->search({
        'me.cobrand' => $self->cobrand->moniker,
    });
}

sub fixed_states {
    [ grep { $_ ne 'fixed - user' } FixMyStreet::DB::Result::Problem->fixed_states ];
}

# When the report was last marked fixed: its latest update that set a fixed
# state, or failing that (e.g. changed on the admin edit page) its last update.
sub fixed_at {
    my ($self, $problem) = @_;
    my $update = $problem->comments->search({
        state => 'confirmed',
        problem_state => [ FixMyStreet::DB::Result::Problem->fixed_states ],
    }, { order_by => { -desc => 'confirmed' }, rows => 1 })->first;
    return $update ? $update->confirmed : $problem->lastupdate;
}

# ------------------------------------------------------------ deadlines

sub deadlines {
    my $self = shift;
    my $cobrand = $self->cobrand;
    my $factor = $cobrand->workflow_setting('irbid_escalation_factor');
    my $now = $self->now;

    my (@overdue, @escalate);
    my $rs = $self->problems->search({
        state => [ FixMyStreet::DB::Result::Problem->open_states ],
        non_public => 0,
    }, { order_by => 'confirmed' });
    while (my $p = $rs->next) {
        next if $p->state eq 'unconfirmed';
        my $hours = $cobrand->sla_hours($p) or next;
        my $age = ($now->epoch - $p->confirmed->epoch) / 3600;
        my $item = { report => $p, hours => $hours, late => int($age - $hours) };
        push @overdue, $item if $age > $hours && !$p->get_extra_metadata('irbid_overdue_sent');
        push @escalate, $item if $age > $hours * $factor && !$p->get_extra_metadata('irbid_escalated_sent');
    }

    $self->_send_deadline_email(\@overdue, 'irbid_overdue_role', 'irbid_overdue_sent', 0);
    $self->_send_deadline_email(\@escalate, 'irbid_escalation_role', 'irbid_escalated_sent', 1);
}

sub role_users {
    my ($self, $role_name) = @_;
    my $body = $self->cobrand->body or return;
    return FixMyStreet::DB->resultset('User')->search({
        'role.name' => $role_name,
        'role.body_id' => $body->id,
        email_verified => 1,
    }, { join => { user_roles => 'role' }, distinct => 1, order_by => 'me.id' })->all;
}

sub _send_deadline_email {
    my ($self, $items, $setting, $flag, $escalation) = @_;
    return unless @$items;
    my $cobrand = $self->cobrand;
    my $role = $cobrand->workflow_setting($setting);
    my @to = $self->role_users($role);
    my @ids = map { $_->{report}->id } @$items;
    unless (@to) {
        warn "No users with the $role role to send to (reports @ids)\n";
        return;
    }
    $self->say_v(($escalation ? 'Escalating' : 'Overdue'), " reports @ids to ",
        join(', ', map { $_->email } @to));
    return unless $self->{commit};

    $cobrand->set_lang_and_domain(undef, 1);
    my $base = $cobrand->base_url_with_lang;
    my $states = FixMyStreet::DB->resultset('State');
    $_->{state} = $states->display($_->{report}->state) foreach @$items;
    my $result = FixMyStreet::Email::send_cron(
        FixMyStreet::DB->schema,
        'irbid-deadlines.txt',
        {
            escalation => $escalation,
            items => $items,
            base => $base,
            admin_url => "$base/admin",
        },
        { To => [ map { [ $_->email, $_->name ] } @to ] },
        undef, $self->{nomail}, $cobrand, 'ar',
    );
    return warn "Failed to send the $role email\n" if $result;
    foreach (@$items) {
        my $p = $_->{report};
        $p->set_extra_metadata($flag => $self->now->iso8601);
        $p->update;
    }
}

# -------------------------------------------------------- questionnaires

sub questionnaires {
    my $self = shift;
    my $cobrand = $self->cobrand;
    my $days = $cobrand->workflow_setting('irbid_autoclose_days');
    my $rs = $self->problems->search({
        state => $self->fixed_states,
        non_public => 0,
        # Only recent changes, so old fixed reports are not asked about.
        lastupdate => { '>', $self->db_time($self->now->subtract(days => $days)) },
    });
    while (my $p = $rs->next) {
        my $fixed_at = $self->fixed_at($p);
        next if $fixed_at < $self->now->subtract(days => $days);
        next if $p->questionnaires->search({ whensent => { '>=', $self->db_time($fixed_at) } })->count;
        my $user = $p->user;
        next if $user->from_body || $p->is_from_abuser
            || !$user->email_verified || !$user->questionnaire_notify;
        $self->send_questionnaire($p);
    }
}

# As FixMyStreet::Script::Questionnaires, for one report.
sub send_questionnaire {
    my ($self, $row) = @_;
    $self->say_v('Questionnaire for report ', $row->id, ' to ', $row->user->email);
    return unless $self->{commit};

    my $cobrand = $self->cobrand;
    $cobrand->set_lang_and_domain($row->lang, 1);
    my %h = map { $_ => $row->$_ } qw/name title detail category/;
    $h{report} = $row;
    $h{fixed_by_staff} = 1;
    $h{created} = Utils::prettify_duration(time() - $row->confirmed->epoch, 'day');

    my $schema = FixMyStreet::DB->schema;
    my $questionnaire = $schema->resultset('Questionnaire')->create({
        problem_id => $row->id,
        whensent => \'current_timestamp',
    });
    my $token = $schema->resultset('Token')->new_result({
        scope => 'questionnaire',
        data => $questionnaire->id,
    });
    $h{url} = $cobrand->base_url_with_lang . '/Q/' . $token->token;

    my $result = FixMyStreet::Email::send_cron(
        $schema, 'questionnaire.txt', \%h,
        { To => [ [ $row->user->email, $row->name ] ] },
        undef, $self->{nomail}, $cobrand, $row->lang,
    );
    if ($result) {
        warn 'Failed to send questionnaire for report ' . $row->id . "\n";
        $questionnaire->delete;
    } else {
        $token->insert;
    }
}

# ------------------------------------------------------------ auto-close

sub autoclose {
    my $self = shift;
    my $cobrand = $self->cobrand;
    my $days = $cobrand->workflow_setting('irbid_autoclose_days');
    my $cutoff = $self->now->subtract(days => $days);
    my $body = $cobrand->body;
    my $user = $body && $body->comment_user;

    my $rs = $self->problems->search({
        state => [ FixMyStreet::DB::Result::Problem->fixed_states ],
        lastupdate => { '<', $self->db_time($cutoff) },
    });
    while (my $p = $rs->next) {
        next if $self->fixed_at($p) >= $cutoff;
        unless ($user) {
            warn "Set a comment user on the municipality's body to close reports automatically\n";
            return;
        }
        $self->say_v('Closing report ', $p->id);
        next unless $self->{commit};
        $cobrand->set_lang_and_domain($p->lang, 1);
        FixMyStreet::DB->schema->txn_do(sub {
            $p->add_to_comments({
                text => sprintf(_('This report has been closed automatically: it was marked fixed %d days ago and the reporter did not say the problem had come back.'), $days),
                user => $user,
                name => $body->name,
                problem_state => 'closed',
                state => 'confirmed',
                confirmed => \'current_timestamp',
                mark_fixed => 0,
                anonymous => 0,
                extra => { auto_closed_by_script => 1, is_body_user => $body->id },
            });
            $p->update({ state => 'closed', lastupdate => \'current_timestamp', send_questionnaire => 0 });
        });
    }
}

1;
