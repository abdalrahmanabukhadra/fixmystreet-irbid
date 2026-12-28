package FixMyStreet::App::Controller::OfficialReport;
use Moose;
use namespace::autoclean;
use DateTime;
use POSIX qw(floor);
use Text::CSV;

BEGIN { extends 'Catalyst::Controller'; }

=head1 NAME

FixMyStreet::App::Controller::OfficialReport - unresolved reports in an area

=head1 DESCRIPTION

GET /official-report gathers the reports that are still unresolved (open
states, public only) so that a resident, a local council or a school
directorate can hand them to the municipality as a documented list.

Only for cobrands whose C<official_report> hook is true (Irbid). Anyone can
use it: it shows only what the site already shows in public (no names or
contact details; photos only once approved).

Parameters:

=over

=item bbox

min_lon,min_lat,max_lon,max_lat: the area shown on the map when the button
was pressed. Without it, the whole area the site covers.

=item filter_category

Optional, one or more category names.

=item format

C<csv> for a spreadsheet (UTF-8 with a byte-order mark, so Excel reads the
Arabic). Otherwise a printable A4 page with a "Print or save as PDF" button.

=back

At most 2000 reports are included; the page says when the list was cut.

=cut

my $LIMIT = 2000;

sub index : Path('/official-report') : Args(0) {
    my ( $self, $c ) = @_;

    $c->detach('/page_error_404_not_found', []) unless $c->cobrand->call_hook('official_report');

    my $where = {
        state => [ FixMyStreet::DB::Result::Problem->open_states() ],
        non_public => 0,
    };

    my $bbox;
    if ( my $param = $c->get_param('bbox') ) {
        my @b = split /,/, $param;
        if ( @b == 4 && !grep { !/^-?\d+(?:\.\d+)?$/ } @b ) {
            $bbox = [ map { $_ + 0 } @b ];
            $where->{longitude} = { -between => [ $bbox->[0], $bbox->[2] ] };
            $where->{latitude} = { -between => [ $bbox->[1], $bbox->[3] ] };
        }
    }

    my @categories = grep { length } map { split /,/ } $c->get_param_list('filter_category');
    $where->{category} = \@categories if @categories;

    my @problems = $c->cobrand->problems->search( $where, {
        order_by => [ 'confirmed', 'id' ],
        rows => $LIMIT + 1,
    } )->all;
    my $cut = @problems > $LIMIT;
    pop @problems if $cut;

    my $now = DateTime->now( time_zone => FixMyStreet->local_time_zone );
    my $state_rs = FixMyStreet::DB->resultset('State');
    my (@rows, %by_category, $supporters);
    foreach my $p (@problems) {
        my $confirmed = $p->confirmed;
        my $days = $confirmed ? floor( ( time() - $confirmed->epoch ) / 86400 ) : undef;
        my $category = $p->category_display;
        my $photo;
        if ( $p->photo && $c->cobrand->photo_approved($p) ) {
            my $first = $p->photos->[0];
            $photo = $first->{url_tn} if $first;
        }
        my $row = {
            id => $p->id,
            category => $category,
            title => $p->title,
            detail => $p->detail,
            confirmed => $confirmed,
            days_open => $days,
            state => $state_rs->display( $p->state, 0, $c->cobrand->moniker ),
            supporters => $p->interest_count || 0,
            latitude => sprintf( '%.5f', $p->latitude ),
            longitude => sprintf( '%.5f', $p->longitude ),
            url => $c->cobrand->base_url_for_report($p) . $p->url,
            photo => $photo,
        };
        push @rows, $row;
        my $cat = $by_category{$category} ||= { name => $category, count => 0, oldest => 0 };
        $cat->{count}++;
        $cat->{oldest} = $days if defined $days && $days > $cat->{oldest};
        $supporters += $row->{supporters};
    }

    $c->stash->{rows} = \@rows;
    $c->stash->{cut} = $cut;
    $c->stash->{limit} = $LIMIT;
    $c->stash->{bbox} = $bbox;
    $c->stash->{categories} = \@categories;
    $c->stash->{by_category} = [ sort { $b->{count} <=> $a->{count} || $a->{name} cmp $b->{name} } values %by_category ];
    $c->stash->{supporters} = $supporters || 0;
    $c->stash->{generated} = $now;
    $c->stash->{reference} = 'IRB-' . $now->strftime('%Y%m%d-%H%M');

    return $c->forward('csv') if ( $c->get_param('format') || '' ) eq 'csv';

    $c->stash->{template} = 'official_report/index.html';
}

sub csv : Private {
    my ( $self, $c ) = @_;

    my @columns = (
        [ _('Report number') => 'id' ],
        [ _('Category') => 'category' ],
        [ _('Details') => 'detail' ],
        [ _('Reported on') => sub { $_[0]{confirmed} ? $_[0]{confirmed}->strftime('%Y-%m-%d %H:%M') : '' } ],
        [ _('Days without a fix') => 'days_open' ],
        [ _('Status') => 'state' ],
        [ _('Supporters') => 'supporters' ],
        [ _('Latitude') => 'latitude' ],
        [ _('Longitude') => 'longitude' ],
        [ _('Report URL') => 'url' ],
    );

    my $csv = Text::CSV->new({ binary => 1, eol => "\r\n" });
    my $out = "\x{FEFF}"; # so spreadsheet programs read the Arabic as UTF-8
    $csv->combine( map { $_->[0] } @columns );
    $out .= $csv->string;
    foreach my $r ( @{ $c->stash->{rows} } ) {
        $csv->combine( map { my $k = $_->[1]; ref $k ? $k->($r) : $r->{$k} // '' } @columns );
        $out .= $csv->string;
    }

    my $filename = sprintf( 'irbid-unresolved-%s.csv', $c->stash->{generated}->strftime('%Y-%m-%d') );
    $c->res->content_type('text/csv; charset=utf-8');
    $c->res->header( 'Content-Disposition' => "attachment; filename=\"$filename\"" );
    $c->res->body($out);
}

__PACKAGE__->meta->make_immutable;

1;
