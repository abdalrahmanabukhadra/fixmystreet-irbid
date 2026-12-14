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

    unless ( $c->user_exists ) {
        $c->res->redirect( $c->uri_for( '/auth', { r => 'report/' . $problem->id } ) );
        $c->detach;
    }

    $c->detach('/page_error_400_bad_request', []) unless $c->req->method eq 'POST';
    $c->forward('/auth/check_csrf_token');

    my $user = $c->user->obj;
    unless ( $c->cobrand->has_seen($problem, $user) ) {
        my $seen = [ @{ $c->cobrand->seen_by($problem) }, $user->id ];
        $problem->set_extra_metadata( irbid_seen_by => $seen );
        $problem->interest_count( scalar @$seen );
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
