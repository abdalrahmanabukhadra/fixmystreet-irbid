/*
 * Irbid: small front-end touches that need no core change.
 *
 * Some multi-choice drop-downs on staff pages (dashboard, user admin) have
 * no placeholder of their own, so the jQuery plugin shows its built-in
 * English "-- Select --". Give them the page's language instead.
 */
(function() {
    if (!window.jQuery || !jQuery.fn.multiSelect) {
        return;
    }
    var none = document.documentElement.lang === 'ar' ? '-- اختر --' : '-- Select --';
    var original = jQuery.fn.multiSelect;
    jQuery.fn.multiSelect = function(settings) {
        settings = jQuery.extend({ noneText: none }, settings);
        return original.call(this, settings);
    };
})();

/*
 * Draw the area the site covers on every map: everything outside it is
 * shaded, the area itself is clear with a green edge, so residents can see
 * where they can report. Same idea as core's area shading (which needs a
 * MapIt server); the shape is the file the server also checks pins against.
 */
(function() {
    if (!window.jQuery || !window.OpenLayers) {
        return;
    }
    jQuery(function() {
        var map = window.fixmystreet && fixmystreet.map;
        if (!map) {
            return;
        }
        jQuery.getJSON('/cobrands/irbid/pilot_area.geojson', function(data) {
            var format = new OpenLayers.Format.GeoJSON({
                internalProjection: map.getProjectionObject(),
                externalProjection: new OpenLayers.Projection('EPSG:4326')
            });
            var world = new OpenLayers.Geometry.LinearRing([
                new OpenLayers.Geometry.Point(-20E6, -20E6),
                new OpenLayers.Geometry.Point(20E6, -20E6),
                new OpenLayers.Geometry.Point(20E6, 20E6),
                new OpenLayers.Geometry.Point(-20E6, 20E6)
            ]);
            var rings = [ world ];
            jQuery.each(format.read(data), function(i, feature) {
                var g = feature.geometry;
                var polygons = g.CLASS_NAME === 'OpenLayers.Geometry.MultiPolygon' ? g.components : [ g ];
                jQuery.each(polygons, function(j, polygon) {
                    rings.push(polygon.components[0]);
                });
            });
            if (rings.length < 2) {
                return;
            }
            var layer = new OpenLayers.Layer.Vector('Irbid area', {
                displayInLayerSwitcher: false,
                // The shading reaches far off-screen; plain SVG drops such shapes.
                renderers: [ 'SVGBig', 'VML', 'Canvas' ],
                styleMap: new OpenLayers.StyleMap({
                    fillColor: '#10201c',
                    fillOpacity: 0.22,
                    strokeColor: '#00463c',
                    strokeWidth: 3,
                    strokeOpacity: 0.9
                })
            });
            layer.addFeatures([ new OpenLayers.Feature.Vector(new OpenLayers.Geometry.Polygon(rings)) ]);
            map.addLayer(layer);
            var pins = map.getLayersByName('Pins')[0];
            if (pins) {
                layer.setZIndex(pins.getZIndex() - 1);
            }
        });
    });
})();

// Residents must add a photo (the server checks too): on the photo step,
// Continue waits until one has been added. Staff pages have no notice.
window.jQuery && jQuery(function($) {
    var $needed = $('.js-irbid-photo-needed');
    if (!$needed.length) { return; }
    var $page = $needed.closest('.js-reporting-page');
    // Core toggles the "(optional)" mark on every category change; the class
    // hides it for good (_irbid.scss).
    $page.addClass('irbid-photo-page');
    $page.on('click', '.js-reporting-page--next', function(e) {
        if ($('#problem_form input[name="upload_fileid"]').val()) {
            $needed.prop('hidden', true);
            return;
        }
        e.preventDefault();
        e.stopPropagation();
        $needed.prop('hidden', false);
        $needed[0].scrollIntoView({ block: 'center' });
    });
});
