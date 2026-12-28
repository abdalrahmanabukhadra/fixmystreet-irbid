# FixMyStreet::Map::Irbid
# OpenStreetMap tiles, like FixMyStreet::Map::OSM, with two more levels to
# zoom out, so the whole of Irbid Qasabah District (about 25 km across) fits
# on a phone screen.

package FixMyStreet::Map::Irbid;

use Moo;
extends 'FixMyStreet::Map::OSM';

has '+min_zoom_level' => ( default => 11 );
has '+zoom_levels' => ( default => 9 );

1;
