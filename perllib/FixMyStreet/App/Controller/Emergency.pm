package FixMyStreet::App::Controller::Emergency;
use Moose;
use namespace::autoclean;

BEGIN { extends 'Catalyst::Controller'; }

=head1 NAME

FixMyStreet::App::Controller::Emergency - light public page for emergency mode

=head1 DESCRIPTION

C</emergency> is a small page with no map and almost no script, for poor
connections during a storm: the emergency message, a reminder to call 911,
a button to report (using the phone's location), and the open reports in the
emergency categories from the last seven days, newest first. Only for
cobrands with C<emergency_categories> (Irbid). See "Emergency mode" in
FixMyStreet::Cobrand::Irbid.

=cut

sub index : Path('/emergency') : Args(0) {
    my ( $self, $c ) = @_;

    $c->detach('/page_error_404_not_found', []) unless $c->cobrand->can('emergency_categories');

    my $categories = $c->cobrand->emergency_categories;
    my @reports = @$categories ? $c->cobrand->problems->search({
        category => $categories,
        state => [ FixMyStreet::DB::Result::Problem->open_states() ],
        non_public => 0,
        confirmed => { '>=', \"current_timestamp - '7 days'::interval" },
    }, { order_by => { -desc => 'confirmed' }, rows => 100 })->all : ();

    $c->stash->{reports} = \@reports;
    $c->stash->{emergency} = $c->cobrand->emergency;
    $c->stash->{template} = 'emergency/index.html';
}

__PACKAGE__->meta->make_immutable;

1;
