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
