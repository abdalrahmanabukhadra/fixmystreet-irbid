package FixMyStreet::Cobrand::Irbid;
use parent 'FixMyStreet::Cobrand::Default';

=head1 NAME

FixMyStreet::Cobrand::Irbid - street reports pilot for Greater Irbid Municipality, Jordan

=head1 DESCRIPTION

Arabic-first (right-to-left), English second. Runs without a MapIt server:
every body covers the built-in "Everywhere" area (MAPIT_URL '' and
MAPIT_TYPES ['ZZZ']) and this cobrand's L</area_check> limits reports to
the pilot polygon in C<data/irbid/pilot_area.geojson> (or the file named by
the C<irbid_pilot_area> entry in COBRAND_FEATURES).

=cut

use strict;
use warnings;
use utf8;

use JSON::MaybeXS;
use Path::Tiny;
use FixMyStreet;

sub site_key { 'irbid' }
sub country { 'JO' }

# First language is the default when the browser asks for neither.
sub languages { [ 'ar,العربية,ar_JO', 'en-gb,English,en_GB' ] }

# Arabic strings come from core's Arabic file with the Irbid translations
# merged over it (bin/irbid/make-po builds autoIrbid.mo). English has no
# autoIrbid.mo, so it shows the original English strings.
sub language_domain { 'autoIrbid' }

# Arabic first: with no ar./en. subdomain, show Arabic rather than letting
# the browser's language decide (core would fall back to English).
sub set_lang_and_domain {
    my ($self, $lang, @args) = @_;
    $lang ||= 'ar';
    return $self->SUPER::set_lang_and_domain($lang, @args);
}

sub enter_postcode_text {
    return _('Enter a nearby street name, landmark or area');
}

sub example_places { [ 'شارع الجامعة', 'دوار القبة' ] }

# Nominatim, limited to Jordan and the Irbid area.
sub disambiguate_location {
    my $self = shift;
    my $lang = $mySociety::Locale::lang || 'ar';
    return {
        %{ $self->SUPER::disambiguate_location() },
        country => 'jo',
        lang => $lang eq 'en-gb' ? 'en' : 'ar',
        town => 'Irbid',
        # Greater Irbid bounding box: north, west, south, east
        bounds => [ 32.62, 35.76, 32.47, 35.95 ],
        centre => '32.5560,35.8500',
        span => '0.15,0.19',
    };
}

sub default_map_zoom { 4 }

sub suggest_duplicates { 1 }

# The cobrand's own body is the municipality; the other three bodies also
# carry cobrand 'irbid' (so their staff can use the site), so core's
# find-by-cobrand would match four rows.
sub body {
    FixMyStreet::DB->resultset('Body')->search(
        { cobrand => 'irbid', name => 'Greater Irbid Municipality' }
    )->first;
}

# /reports goes straight to the municipality's list of reports: the
# all-bodies summary is not useful for a single-municipality pilot.
sub all_reports_single_body { { name => 'Greater Irbid Municipality' } }

# The only MapIt area is the fake "Everywhere" one, so name it as the
# pilot area on the alerts page.
sub council_rss_alert_options {
    my ( $self, $all_areas, $c ) = @_;
    my $name = _('the pilot area');
    my @options = map { {
        type     => 'council',
        id       => sprintf( 'area:%s', $_->{id} ),
        text     => sprintf( _('Problems within %s'), $name ),
        rss_text => sprintf( _('RSS feed of problems within %s'), $name ),
        uri      => $c->uri_for( '/rss/area/' . $_->{id} ),
    } } values %$all_areas;
    return ( \@options, undef );
}

# Municipality staff (the coordinator and supervisors) can use the admin,
# limited by their role's permissions. Other bodies only receive emails.
sub admin_allow_user {
    my ( $self, $user ) = @_;
    return 1 if $user->is_superuser;
    my $body = $self->body or return;
    return $user->from_body && $user->from_body->id == $body->id;
}

# Emails link back to the language the report was made in.
sub base_url_with_lang {
    my $self = shift;
    my $base = $self->base_url;
    my $lang = $mySociety::Locale::lang || 'ar';
    my $code = $lang =~ /^en/ ? 'en' : 'ar';
    $base =~ s{^(https?://)(?:ar\.|en\.)?}{$1$code.};
    return $base;
}

# Same page in the other language: the language is chosen by subdomain.
sub language_switch_url {
    my ($self, $code) = @_;
    my $uri = $self->{c}->req->uri->clone;
    (my $host = $uri->host) =~ s/^(?:ar|en)\.//;
    $uri->host("$code.$host");
    return $uri->as_string;
}

=head2 area_check

Reject pins outside the pilot polygon. The Fake MapIt returns "Everywhere"
for any point, so this is the only geographic restriction.

=cut

sub area_check {
    my ($self, $params, $context) = @_;
    my $c = $self->{c} or return (1, '');
    my ($lat, $lon) = ($c->stash->{latitude}, $c->stash->{longitude});
    return (1, '') unless defined $lat && defined $lon;
    return (1, '') if $self->point_in_pilot_area($lat, $lon);
    return (0, _('That location is outside the pilot area. Please choose a spot inside the marked neighbourhood.'));
}

my $pilot_polygons;
sub pilot_polygons {
    my $self = shift;
    return $pilot_polygons if $pilot_polygons;
    my $file = $self->feature('irbid_pilot_area')
        || FixMyStreet->path_to('data/irbid/pilot_area.geojson')->stringify;
    my $geo = decode_json(path($file)->slurp_raw);
    my @features = $geo->{type} eq 'FeatureCollection' ? @{$geo->{features}} : ($geo);
    my @polys;
    foreach my $f (@features) {
        my $g = $f->{geometry} || $f;
        if ($g->{type} eq 'Polygon') {
            push @polys, $g->{coordinates}[0];
        } elsif ($g->{type} eq 'MultiPolygon') {
            push @polys, map { $_->[0] } @{$g->{coordinates}};
        }
    }
    return $pilot_polygons = \@polys;
}

# Ray casting; GeoJSON coordinates are [lon, lat].
sub point_in_pilot_area {
    my ($self, $lat, $lon) = @_;
    foreach my $ring (@{$self->pilot_polygons}) {
        my $inside = 0;
        for (my $i = 0, my $j = $#$ring; $i <= $#$ring; $j = $i++) {
            my ($xi, $yi) = @{$ring->[$i]};
            my ($xj, $yj) = @{$ring->[$j]};
            if ((($yi > $lat) != ($yj > $lat))
                && ($lon < ($xj - $xi) * ($lat - $yi) / ($yj - $yi) + $xi)) {
                $inside = !$inside;
            }
        }
        return 1 if $inside;
    }
    return 0;
}

1;
