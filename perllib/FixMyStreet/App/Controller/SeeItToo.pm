package FixMyStreet::App::Controller::SeeItToo;
use Moose;
use namespace::autoclean;

BEGIN { extends 'Catalyst::Controller'; }

=head1 NAME

FixMyStreet::App::Controller::SeeItToo - "I see it too" on a report

=head1 DESCRIPTION

POST /seeit/<report id> adds the signed-in user to the people who see a
report's problem, once per person, and subscribes them to the report's
updates. Only for cobrands whose C<see_it_too> hook is true (Irbid).

The people are kept in the report's C<irbid_seen_by> extra field and their
number in C<interest_count>.

Residents who have not signed in can support a report too (the button
"I support this report / the problem is still there" offered instead of
sending a duplicate). They are counted once per browser session, in the
report's C<irbid_anon_support> extra field, and added to C<interest_count>.
This is weaker than the signed-in count (clearing cookies allows another
vote), which staff should bear in mind.

=head2 has_supported

True if the current visitor has already supported or seen this report.

=cut

sub has_supported {
    my ( $class, $c, $problem ) = @_;
    return $c->cobrand->has_seen($problem, $c->user->obj) if $c->user_exists;
    return 0 unless $c->sessionid;
    return scalar grep { $_ == $problem->id } @{ $c->session->{irbid_supported} || [] };
}

=pod

=cut

sub index : Path('/seeit') : Args(1) {
    my ( $self, $c, $id ) = @_;

    $c->detach('/page_error_404_not_found', []) unless $c->cobrand->call_hook('see_it_too');
    $c->detach('/page_error_404_not_found', []) unless $id =~ /^\d+$/;

    my $problem = $c->cobrand->problems->search({
        id => $id,
        state => [ FixMyStreet::DB::Result::Problem->open_states() ],
        non_public => 0,
    })->first or $c->detach('/page_error_404_not_found', []);

    $c->detach('/page_error_400_bad_request', []) unless $c->req->method eq 'POST';
    $c->forward('/auth/check_csrf_token');

    unless ( $c->user_exists ) {
        unless ( $self->has_supported($c, $problem) ) {
            my $anon = ( $problem->get_extra_metadata('irbid_anon_support') || 0 ) + 1;
            $problem->set_extra_metadata( irbid_anon_support => $anon );
            $problem->interest_count( ( $problem->interest_count || 0 ) + 1 );
            $problem->update;
            my @mine = ( $problem->id, @{ $c->session->{irbid_supported} || [] } );
            $c->session->{irbid_supported} = [ grep { defined } @mine[0..49] ];
        }
        $c->res->redirect( $c->uri_for( $problem->url ) . '#seen' );
        $c->detach;
    }

    my $user = $c->user->obj;
    unless ( $c->cobrand->has_seen($problem, $user) ) {
        my $seen = [ @{ $c->cobrand->seen_by($problem) }, $user->id ];
        $problem->set_extra_metadata( irbid_seen_by => $seen );
        $problem->interest_count( scalar(@$seen) + ( $problem->get_extra_metadata('irbid_anon_support') || 0 ) );
        $problem->update;
        $user->create_alert( $problem->id, {
            cobrand => $c->cobrand->moniker,
            cobrand_data => $problem->cobrand_data,
            lang => $c->stash->{lang_code},
        } );
    }

    $c->res->redirect( $c->uri_for( $problem->url ) . '#seen' );
}

__PACKAGE__->meta->make_immutable;

1;
