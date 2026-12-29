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
    // A photo is optional for the emergency categories (emergency mode).
    var optional = ($needed.data('optionalCategories') || '').split('|');
    $page.on('click', '.js-reporting-page--next', function(e) {
        var category = $('#form_category_fieldset input:checked').val();
        if ($('#problem_form input[name="upload_fileid"]').val() || (category && optional.indexOf(category) > -1)) {
            $needed.prop('hidden', true);
            return;
        }
        e.preventDefault();
        e.stopPropagation();
        $needed.prop('hidden', false);
        $needed[0].scrollIntoView({ block: 'center' });
    });
});

// Possible duplicates while reporting (core's duplicate suggestions, within
// 50 metres): core's "this is the problem" button only offers email updates.
// Replace it with one that adds the resident's support to that report
// (POST /seeit/<id>, no account needed) and opens it, so no duplicate is sent.
window.jQuery && jQuery(function($){
    if (!$('#problem_form').length || !window.fixmystreet) { return; }
    // Core fires maps:render_duplicates only on wide screens, so watch the
    // list instead (core adds its button in the same step as the list).
    var list = document.querySelector('#js-duplicate-reports ul');
    if (!list || !window.MutationObserver) { return; }
    new MutationObserver(function(){
        var label = $('.js-irbid-support-label').data('label');
        var token = $('#problem_form input[name="token"]').val();
        if (!label) { return; }
        $('#js-duplicate-reports .item-list__item').each(function(){
            var $li = $(this);
            var id = parseInt($li.data('reportId'), 10);
            if (!id) { return; }
            var $actions = $li.find('.item-list__item--expandable__actions');
            if ($actions.find('.irbid-support-button').length) { return; }
            $actions.find('.btn--primary').remove();
            var $button = $('<button type="button" class="btn btn--small btn--primary irbid-support-button"></button>').text(label);
            $button.on('click', function(e){
                e.preventDefault();
                var $form = $('<form method="post"></form>').attr('action', '/seeit/' + id);
                $('<input type="hidden" name="token">').val(token).appendTo($form);
                $form.appendTo('body').trigger('submit');
            });
            $actions.append($button);
        });
    }).observe(list, { childList: true, subtree: true });
});

// "Official report" export on the map of all reports: send the area shown on
// the map and the chosen categories along with the link.
window.jQuery && jQuery(function($){
    $(document).on('click', '.js-irbid-export', function(){
        var params = {};
        if ($(this).data('format')) { params.format = $(this).data('format'); }
        var map = window.fixmystreet && fixmystreet.map;
        if (map && window.OpenLayers) {
            var b = map.getExtent().transform(map.getProjectionObject(), new OpenLayers.Projection('EPSG:4326'));
            params.bbox = [b.left, b.bottom, b.right, b.top].map(function(n){ return n.toFixed(6); }).join(',');
        }
        var cats = $('#filter_categories').val();
        if (cats && cats.length) { params.filter_category = cats.join(','); }
        this.href = '/official-report?' + $.param(params);
    });
});

// Continuing a report kept on the phone while offline (core's offline drafts,
// /report/new?restoreDraft=<id>): the draft's title is the type tapped on the
// offline page (templates/web/irbid/offline/fallback.html), so pick the
// category with that name once the list has loaded.
window.jQuery && jQuery(function($){
    var id = new URLSearchParams(location.search).get('restoreDraft');
    if (!id || !window.idbKeyval) { return; }
    idbKeyval.get('draftOfflineReports').then(function(drafts) {
        var draft = drafts && drafts[id];
        if (!draft || !draft.title) { return; }
        var tries = 0;
        (function pick() {
            var $label = $('#form_category_fieldset label').filter(function() {
                return $.trim($(this).text()) === draft.title;
            }).first();
            if ($label.length) {
                var $input = $('#' + $label.attr('for'));
                if (!$input.prop('checked')) { $input.prop('checked', true).trigger('change'); }
            } else if (tries++ < 40) {
                setTimeout(pick, 250);
            }
        })();
    });
});

// Pressing Send with no connection: keep the filled-in form on the page and
// send it by itself as soon as the phone is back online, instead of showing
// the browser's error page (which would lose the answers).
(function(){
    var waiting = null;
    document.addEventListener('submit', function(e) {
        var form = e.target;
        if (!form || !form.getAttribute || form.getAttribute('id') !== 'mapForm' || navigator.onLine !== false) { return; }
        e.preventDefault();
        e.stopImmediatePropagation();
        var note = document.querySelector('.js-irbid-offline-wait');
        if (note) {
            note.hidden = false;
            note.scrollIntoView({ block: 'center' });
        }
        if (waiting) { return; }
        var submitter = e.submitter;
        waiting = function() {
            window.removeEventListener('online', waiting);
            waiting = null;
            if (note) { note.hidden = true; }
            if (form.requestSubmit) { form.requestSubmit(submitter || undefined); }
            else { form.submit(); }
        };
        window.addEventListener('online', waiting);
    }, true);
})();
