package FixMyStreet::App::Controller::Admin::Emergency;
use Moose;
use namespace::autoclean;
use DateTime;

BEGIN { extends 'Catalyst::Controller'; }

=head1 NAME

FixMyStreet::App::Controller::Admin::Emergency - switch emergency mode

=head1 DESCRIPTION

C</admin/emergency>: municipality supervisors (and admins) switch emergency
mode on or off, with a short message in Arabic and English shown on every
page. See "Emergency mode" in FixMyStreet::Cobrand::Irbid. Each change is
written to the admin log.

=cut

sub auto : Private {
    my ( $self, $c ) = @_;
    $c->detach('/page_error_404_not_found', []) unless $c->cobrand->can('user_can_switch_emergency');
    $c->detach('/page_error_403_access_denied', []) unless $c->cobrand->user_can_switch_emergency;
}

sub index : Path : Args(0) {
    my ( $self, $c ) = @_;

    my $body = $c->cobrand->body or $c->detach('/page_error_404_not_found', []);
    my $state = $body->get_extra_metadata('irbid_emergency') || {};

    if ( $c->req->method eq 'POST' ) {
        $c->forward('/auth/check_csrf_token');
        my $on = $c->get_param('on') ? 1 : 0;
        my %new = (
            on => $on,
            message_ar => _trim( $c->get_param('message_ar') ),
            message_en => _trim( $c->get_param('message_en') ),
        );
        if ( $on && !$new{message_ar} && !$new{message_en} ) {
            $c->stash->{error} = _('Please write the message residents will see.');
        } else {
            $new{since} = $on && $state->{on} ? $state->{since} : ( $on ? time() : undef );
            $new{by} = $c->user->id;
            $body->set_extra_metadata( irbid_emergency => \%new );
            $body->update;
            $c->forward( '/admin/log_edit', [ $body->id, 'body', $on ? 'emergency_on' : 'emergency_off' ] );
            $c->stash->{status_message} = $on ? _('Emergency mode is on.') : _('Emergency mode is off.');
            $state = \%new;
        }
    }

    $c->stash->{state} = $state;
    $c->stash->{since} = $state->{since} ? DateTime->from_epoch( epoch => $state->{since}, time_zone => FixMyStreet->local_time_zone ) : undef;
    $c->stash->{categories} = [ grep { $_->get_extra_metadata('irbid_emergency') }
        $body->contacts->search({ state => 'confirmed' }, { order_by => 'category' })->all ];
    $c->forward('/auth/get_csrf_token');
}

sub _trim {
    my $s = shift // '';
    $s =~ s/^\s+|\s+$//g;
    $s =~ s/[\r\n]+/ /g;
    return substr( $s, 0, 300 );
}

__PACKAGE__->meta->make_immutable;

1;
