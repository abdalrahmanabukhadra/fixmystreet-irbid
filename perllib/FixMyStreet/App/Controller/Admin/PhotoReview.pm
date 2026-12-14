package FixMyStreet::App::Controller::Admin::PhotoReview;
use Moose;
use namespace::autoclean;

BEGIN { extends 'Catalyst::Controller'; }

=head1 NAME

FixMyStreet::App::Controller::Admin::PhotoReview - approve photos before they are public

=head1 DESCRIPTION

For cobrands that hold photos until staff approve them (Irbid: see
C<allow_photo_display> and C<photo_approved> in FixMyStreet::Cobrand::Irbid).

Lists reports and residents' updates whose photos are not yet approved.
Approving sets C<irbid_photo_approved> on the report or update. To black out
faces or number plates, or to remove a photo, staff open the report and use
the moderation tools (core's "Redact"), then approve here.

Needs the C<moderate> permission (C<user_can_review_photos>).

=cut

sub auto : Private {
    my ( $self, $c ) = @_;
    $c->detach('/page_error_404_not_found', []) unless $c->cobrand->can('user_can_review_photos');
    $c->detach('/page_error_403_access_denied', []) unless $c->cobrand->user_can_review_photos;
}

sub index : Path : Args(0) {
    my ( $self, $c ) = @_;

    $c->forward('/auth/get_csrf_token');
    if ( $c->req->method eq 'POST' ) {
        $c->forward('/auth/check_csrf_token');
        if ( my $item = $c->forward('find_item', [ $c->get_param('approve') ]) ) {
            $item->set_extra_metadata( irbid_photo_approved => 1 );
            $item->update;
            my ($type) = $c->get_param('approve') =~ /^(\w+):/;
            $c->forward( '/admin/log_edit', [ $item->id, $type eq 'problem' ? 'problem' : 'update', 'photo_approved' ] );
            $c->stash->{status_message} = _('Photo approved and now public.');
        }
    }

    my $cobrand = $c->cobrand;
    my @problems = grep { !$cobrand->photo_approved($_) } $cobrand->problems->search({
        photo => { '!=', undef },
        state => [ FixMyStreet::DB::Result::Problem->visible_states() ],
    }, { order_by => { -desc => 'confirmed' }, rows => 500 })->all;

    my @updates = grep { !$cobrand->photo_approved($_) } $cobrand->updates->search({
        'me.photo' => { '!=', undef },
        'me.state' => 'confirmed',
    }, { order_by => { -desc => 'me.confirmed' }, rows => 500, prefetch => 'user' })->all;

    $c->stash->{pending_problems} = \@problems;
    $c->stash->{pending_updates} = \@updates;
    $c->stash->{template} = 'admin/photoreview/index.html';
}

sub find_item : Private {
    my ( $self, $c, $key ) = @_;
    return unless $key && $key =~ /^(problem|update):(\d+)$/;
    my ($type, $id) = ($1, $2);
    return $type eq 'problem'
        ? $c->cobrand->problems->find($id)
        : $c->cobrand->updates->find($id);
}

__PACKAGE__->meta->make_immutable;

1;
