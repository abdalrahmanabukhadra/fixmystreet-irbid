package FixMyStreet::Cobrand::Irbid;
use parent 'FixMyStreet::Cobrand::Default';

=head1 NAME

FixMyStreet::Cobrand::Irbid - street reports pilot for Greater Irbid Municipality, Jordan

=head1 DESCRIPTION

Arabic-first (right-to-left), English second. Runs without a MapIt server:
every body covers the built-in "Everywhere" area (MAPIT_URL '' and
MAPIT_TYPES ['ZZZ']) and this cobrand's L</area_check> limits reports to
the pilot polygon in C<web/cobrands/irbid/pilot_area.geojson> (also drawn on
the maps by C<web/cobrands/irbid/js.js>; the file named by the
C<irbid_pilot_area> entry in COBRAND_FEATURES, if set, is used for the check
only).

=cut

use strict;
use warnings;
use utf8;

use JSON::MaybeXS;
use Scalar::Util qw(blessed);
use DateTime::Format::Pg;
use Path::Tiny;
use URI;
use mySociety::EmailUtil;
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
        bounds => [ 32.67, 35.70, 32.48, 35.96 ],  # Irbid Qasabah District
        centre => '32.5560,35.8500',
        span => '0.15,0.19',
    };
}

# Map::Irbid starts two levels further out than core's maps, so 6 here is
# the same street-level view as core's 4.
sub map_type { 'Irbid' }
sub default_map_zoom { 6 }

sub suggest_duplicates { 1 }

# "Start a report with a photo" on the home page (core's image_first): the
# photo's own location, or the phone's location if it was just taken, opens
# the report form at that spot. On unless COBRAND_FEATURES turns it off.
sub feature {
    my ($self, $feature) = @_;
    my $value = $self->SUPER::feature($feature);
    return $value // 1 if $feature eq 'image_first';
    return $value;
}

# The cobrand's own body is the municipality; the other three bodies also
# carry cobrand 'irbid' (so their staff can use the site), so core's
# find-by-cobrand would match four rows.
sub body {
    FixMyStreet::DB->resultset('Body')->search(
        { cobrand => 'irbid', name => 'Greater Irbid Municipality' }
    )->first;
}

# Some core jobs (e.g. the inactive-account warning) send email without
# saying which language: use the language currently set, so the Arabic
# templates in templates/email/irbid/ar/ are found.
sub path_to_email_templates {
    my ($self, $lang_code) = @_;
    $lang_code ||= FixMyStreet::DB->schema->lang;
    return $self->SUPER::path_to_email_templates($lang_code);
}

=head2 permission_body_override

Municipality staff keep their permissions on a report after passing it to
one of the other bodies (by changing its category), so they can still
record what happened: the other bodies only receive reports by email.

=cut

sub permission_body_override {
    my ($self, $body_ids) = @_;
    my $gim = $self->body or return;
    my %pilot = map { $_ => 1 } FixMyStreet::DB->resultset('Body')
        ->search({ cobrand => 'irbid' })->get_column('id')->all;
    return unless grep { $pilot{$_} } @$body_ids;
    # Unchanged if it already includes the municipality: core's admin pages
    # treat more than one body here as "several bodies".
    return if grep { $_ == $gim->id } @$body_ids;
    return [ @$body_ids, $gim->id ];
}

# /reports goes straight to the municipality's list of reports: the
# all-bodies summary is not useful for a single-municipality pilot.
sub all_reports_single_body { { name => 'Greater Irbid Municipality' } }

# The only MapIt area is the fake "Everywhere" one, so name it as the
# pilot area on the alerts page.
sub council_rss_alert_options {
    my ( $self, $all_areas, $c ) = @_;
    my $name = _('Irbid Qasabah District');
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
    # A bare IP address (a phone on the same Wi-Fi as a preview) has no
    # subdomains; nip.io names point back to that same address.
    $host .= '.nip.io' if $host =~ /^\d+\.\d+\.\d+\.\d+$/;
    $uri->host("$code.$host");
    return $uri->as_string;
}

=head1 WORKFLOW (milestone 4)

=head2 Settings

Defaults, each overridable in COBRAND_FEATURES (C<feature_name: { irbid: value }>):

=over 4

=item * irbid_escalation_factor (1.5): a report is escalated to supervisors
once it has been open this many times its category's time limit.

=item * irbid_autoclose_days (14): fixed reports that the reporter has not
reopened are closed after this many days.

=item * irbid_overdue_role (Coordinator) and irbid_escalation_role
(Supervisor): the municipality staff roles that get the overdue and
escalation emails.

=back

The time limit itself is per category, in calendar hours, edited on the
category's admin page (stored as the contact's C<irbid_sla_hours>).

=cut

my %DEFAULTS = (
    irbid_escalation_factor => 1.5,
    irbid_autoclose_days => 14,
    irbid_overdue_role => 'Coordinator',
    irbid_escalation_role => 'Supervisor',
);
sub workflow_setting {
    my ($self, $name) = @_;
    my $v = $self->feature($name);
    return defined $v && $v ne '' ? $v : $DEFAULTS{$name};
}

# Category time limit in hours, or undef.
sub sla_hours {
    my ($self, $problem) = @_;
    my $contact = $problem->contact or return;
    my $hours = $contact->get_extra_metadata('irbid_sla_hours');
    return $hours && $hours > 0 ? $hours : undef;
}

# Edited on the category page (templates/web/irbid/admin/bodies/_type_field.html).
sub contact_extra_fields { [ 'irbid_sla_hours' ] }

sub contact_extra_fields_validation {
    my ($self, $contact, $errors) = @_;
    my $hours = $contact->get_extra_metadata('irbid_sla_hours');
    if (defined $hours && $hours ne '') {
        if ($hours =~ /^\d+$/ && $hours > 0) {
            $contact->set_extra_metadata(irbid_sla_hours => $hours + 0);
        } else {
            $errors->{irbid_sla_hours} = _('The time limit must be a whole number of hours.');
        }
    } else {
        $contact->unset_extra_metadata('irbid_sla_hours');
    }
}

=head2 Photos are held until a member of staff approves them

Photos on reports and on residents' updates are not shown publicly until
someone with the C<moderate> permission approves them on /admin/photoreview
(they can first black out faces or number plates with the moderation
"Redact" tool). Photos added by staff are shown at once. Staff who can
moderate see every photo.

=cut

sub photo_approved {
    my ($self, $obj) = @_;
    my $extra;
    if (blessed $obj) {
        return 1 if $obj->get_extra_metadata('irbid_photo_approved');
        return 1 if $obj->isa('FixMyStreet::DB::Result::Comment') && $obj->user && $obj->user->from_body;
        return 0;
    }
    # Some lists pass a plain hash with the extra column still encoded.
    $extra = $obj->{extra};
    $extra = eval { decode_json($extra) } if $extra && !ref $extra;
    return ref $extra eq 'HASH' && $extra->{irbid_photo_approved} ? 1 : 0;
}

# Municipality staff with the moderate permission review photos for every
# report, including ones passed on to another body.
sub user_can_review_photos {
    my ($self) = @_;
    my $c = $self->{c} or return 0;
    return 0 unless $c->user_exists;
    my $user = $c->user;
    return 1 if $user->is_superuser;
    my $body = $self->body or return 0;
    return $user->from_body && $user->from_body->id == $body->id
        && $user->has_body_permission_to('moderate');
}

# Photos are copied to web/photo/ the first time they are served, and the
# web server then serves those copies to anyone: only do that once approved.
sub photo_cacheable {
    my ($self, $obj) = @_;
    return $self->photo_approved($obj) ? 1 : 0;
}

sub allow_photo_display {
    my ($self, $obj, $num) = @_;
    return 0 unless $obj;
    return 1 if $self->photo_approved($obj) || $self->user_can_review_photos;
    return 1 if $self->is_own_report($obj);
    return 0;
}

# The person who made a report sees its photo before it is approved: by their
# account if signed in, or, without an account, on the phone or browser they
# sent it from (the report is remembered in their session; see
# report_new_munge_after_insert). Nobody else does, and the photo is not
# cached to disk (photo_cacheable).
sub is_own_report {
    my ($self, $problem) = @_;
    my $c = $self->{c} or return 0;
    return 0 unless blessed $problem && $problem->isa('FixMyStreet::DB::Result::Problem');
    return 1 if $c->user_exists && !$problem->get_extra_metadata('contributed_as')
        && $problem->user_id == $c->user->id;
    return 0 unless $c->can('session') && $c->sessionid;
    return scalar grep { $_ == $problem->id } @{ $c->session->{irbid_my_reports} || [] };
}

sub report_new_munge_after_insert {
    my ($self, $report) = @_;
    my $c = $self->{c} or return;
    my @mine = ($report->id, @{ $c->session->{irbid_my_reports} || [] });
    $c->session->{irbid_my_reports} = [ grep { defined } @mine[0..19] ];
    $self->follow_by_email($report);
}

=head2 Emergency mode

A supervisor (or an admin) switches it on at C</admin/emergency>
(FixMyStreet::App::Controller::Admin::Emergency), with a short message in
Arabic and English. While it is on:

=over

=item * every page shows the message, a reminder to call 911 if a life is in
danger, and a link to C</emergency>, a very light page listing the open
emergency reports (FixMyStreet::App::Controller::Emergency);

=item * the emergency categories (contacts with the C<irbid_emergency> extra
metadata, made by bin/irbid/seed) come first in the list on the report
form, and a photo is optional for them.

=back

While it is off, residents are not offered those categories (staff still
see them). The state is kept in the municipality body's C<irbid_emergency>
extra metadata: C<{ on, message_ar, message_en, by, since }>.

=cut

sub emergency {
    my $self = shift;
    my $body = $self->body or return;
    my $e = $body->get_extra_metadata('irbid_emergency') or return;
    return $e->{on} ? $e : undef;
}

sub emergency_message {
    my $self = shift;
    my $e = $self->emergency or return;
    my $lang = $self->{c} && $self->{c}->stash->{lang_code} || 'ar';
    return $lang eq 'ar' ? ($e->{message_ar} || $e->{message_en}) : ($e->{message_en} || $e->{message_ar});
}

sub emergency_categories {
    my $self = shift;
    return $self->{irbid_emergency_categories} ||= do {
        my $body = $self->body;
        $body ? [ map { $_->category } grep { $_->get_extra_metadata('irbid_emergency') }
            $body->contacts->search({ state => 'confirmed' })->all ] : [];
    };
}

sub munge_report_new_category_list {
    my ($self, $options, $contacts, $extras) = @_;
    my $c = $self->{c};
    my %emergency = map { $_ => 1 } @{ $self->emergency_categories };
    return unless %emergency;
    my $staff = $c && $c->user_exists && $c->user->from_body;
    if (!$self->emergency && !$staff) {
        @$options = grep { !$emergency{$_->category} } @$options;
        @$contacts = grep { !$emergency{$_->category} } @$contacts;
    }
}

# Core sorts the list by name; while emergency mode is on, the emergency
# types come first.
sub munge_mixed_category_groups {
    my ($self, $list) = @_;
    return unless $self->emergency;
    my %emergency = map { $_ => 1 } @{ $self->emergency_categories };
    my $is = sub { my $x = shift; blessed($x) && $emergency{$x->category} };
    @$list = ((grep { $is->($_) } @$list), (grep { !$is->($_) } @$list));
}

=head2 offline_types

The names of the municipality's public categories, in the page's language,
for the offline page (templates/web/irbid/offline/fallback.html). Tapping
one keeps it as the draft's title; continuing the draft online picks the
category with that name (web/cobrands/irbid/js.js).

=cut

sub offline_types {
    my $self = shift;
    my $body = $self->body or return [];
    my @contacts = grep { !$_->get_extra_metadata('irbid_emergency') }
        $body->contacts->search({ state => 'confirmed' }, { order_by => 'category' })->all;
    return [ map { $_->category_display } @contacts ];
}

=head2 Following a report by email, without an account

On the last step a resident who has not signed in can give an email address
(C<irbid_follow_email>). After the report is saved, an unconfirmed
"updates on this report" alert is made for that address and a confirmation
email is sent (C<irbid-follow-confirm>); the link in it confirms the alert,
using core's alert tokens (C</A/...>). The address is not shown on the
report and the report stays anonymous.

=cut

sub follow_email_param {
    my ($self, $c) = @_;
    return if $c->user_exists;
    my $email = lc( $c->get_param('irbid_follow_email') // '' );
    $email =~ s/\s+//g;
    return $email;
}

sub follow_by_email {
    my ($self, $report) = @_;
    my $c = $self->{c} or return;
    my $email = $self->follow_email_param($c) or return;
    return unless mySociety::EmailUtil::is_valid_email($email);

    my $user = $c->model('DB::User')->find_or_create({ email => $email });
    my $alert = $c->model('DB::Alert')->find_or_create({
        user => $user,
        alert_type => 'new_updates',
        parameter => $report->id,
        cobrand => $self->moniker,
        cobrand_data => '',
        lang => $c->stash->{lang_code},
    });
    return if $alert->confirmed;

    my $token = $c->model('DB::Token')->create({
        scope => 'alert',
        data => { id => $alert->id, type => 'subscribe' },
    });
    $c->stash->{token_url} = $c->uri_for_email( '/A', $token->token );
    $c->stash->{report} = $report;
    $c->send_email( 'irbid-follow-confirm.txt', { to => $email } );
    $c->session->{irbid_follow_sent} = $report->id;
}

=head2 Status rules

Staff marking a report fixed must attach an "after" photo; rejecting a
report needs a public explanation for the reporter (a duplicate can give
the original report's number instead).

=cut

sub _is_staff_fixed { my $s = shift; $s ne 'fixed - user' && FixMyStreet::DB::Result::Problem->fixed_states()->{$s} }
sub _is_rejection { my $s = shift; $s ne 'closed' && FixMyStreet::DB::Result::Problem->closed_states()->{$s} }

sub _status_errors {
    my ($self, %p) = @_;
    my %errors;
    return \%errors if $p{new} eq $p{old};
    if (_is_staff_fixed($p{new}) && !$p{photo}) {
        $errors{photo} = _('Please add an “after” photo showing the fix before marking the report fixed.');
    }
    if (_is_rejection($p{new}) && !$p{text} && !($p{new} eq 'duplicate' && $p{duplicate_of})) {
        $errors{update} = _('Please explain to the reporter why the report is being rejected.');
    }
    return \%errors;
}

# The update form (staff can change the state there too).
sub update_check_for_errors {
    my ($self, $update) = @_;
    my $c = $self->{c};
    my $new = $c->get_param('state') or return {};
    return $self->_status_errors(
        new => $new, old => $update->problem->state,
        photo => $c->stash->{upload_fileid}, text => $update->text,
    );
}

# The staff inspector form on the report page.
sub report_inspect_check_for_errors {
    my ($self, $problem) = @_;
    my $c = $self->{c};
    return [] unless $problem->is_column_changed('state');
    # Not saved yet, so the database still has the previous state.
    my $old = $problem->result_source->resultset->find($problem->id)->state;
    my $errors = $self->_status_errors(
        new => $problem->state, old => $old,
        photo => $c->stash->{upload_fileid},
        text => $c->get_param('include_update') && $c->get_param('public_update'),
        duplicate_of => $c->get_param('duplicate_of'),
    );
    return [ values %$errors ];
}

# Core sends its questionnaire four weeks after a report is sent; Irbid
# instead asks the reporter as soon as staff mark it fixed
# (FixMyStreet::Script::Irbid, run by bin/irbid/workflow).
sub send_questionnaire { 0 }

=head2 Quick reporting

Residents do not need an account: the last step has one big "Send" button
(core's C<report_anonymously> button) and, under it, a link to sign in for
those who want to follow their reports. Reports sent without an account go
straight on the map; their photos still wait for staff approval.

Nobody types: the resident picks a category and answers its questions by
tapping (the questions are the categories' extra fields, set up by
F<bin/irbid/seed> and editable in the admin). The title is the category's
name and the description lists the answers, so staff and emails read as
before.

Residents must add a photo. Staff do not, as they often enter reports taken
by phone (core's per-category C<photo_required> would stop them too).

=cut

sub allow_anonymous_reports { 'button' }

sub anonymous_account {
    my $self = shift;
    my $host = URI->new($self->base_url)->host;
    return { email => "anonymous\@$host", name => 'مقيم (دون حساب)' };
}

# The other three bodies only get reports that staff move to them (their
# categories are staff-only), so residents report to the municipality alone;
# otherwise core warns residents that those bodies' contact details are
# missing, and marks every report as not sent to them.
sub munge_report_new_bodies {
    my ($self, $bodies) = @_;
    my $c = $self->{c};
    return if $c->user_exists && $c->user->from_body;
    my $gim = $self->body or return;
    return unless $bodies->{$gim->id};
    %$bodies = ( $gim->id => $bodies->{$gim->id} );
}

sub report_check_for_errors {
    my ($self, $c) = @_;
    $self->fill_in_title_and_detail($c);
    my %errors = $self->SUPER::report_check_for_errors($c);
    my $follow = $self->follow_email_param($c);
    $errors{irbid_follow_email} = _('Please check your email address is correct')
        if $follow && !mySociety::EmailUtil::is_valid_email($follow);
    my $report = $c->stash->{report};
    my $emergency = $report && $report->category && grep { $_ eq $report->category } @{ $self->emergency_categories };
    $errors{photo} = _('Please add a photo of the problem.')
        if $self->photo_needed($c) && !$emergency && !$c->stash->{upload_fileid};
    return %errors;
}

sub photo_needed {
    my ($self, $c) = @_;
    return !($c->user_exists && $c->user->from_body);
}

sub fill_in_title_and_detail {
    my ($self, $c) = @_;
    my $report = $c->stash->{report};
    return unless $report->category;
    unless (length($report->title // '')) {
        # The report has no body yet, so find its category among the page's.
        my ($contact) = grep { $_->category eq $report->category } @{ $c->stash->{contacts} || [] };
        $report->title($contact ? $contact->category_display : $report->category);
    }
    return if length($report->detail // '');

    my %answer = map { $_->{name} => $_->{value} } @{ $report->get_extra_fields };
    my @lines;
    foreach my $q (@{ $c->stash->{category_extras}{$report->category} || [] }) {
        my $value = $answer{$q->{code}};
        next unless defined $value && length $value;
        my ($picked) = grep { $_->{key} eq $value } @{ $q->{values} || [] };
        push @lines, _($q->{description}) . ' ' . _($picked ? $picked->{name} : $value);
    }
    $report->detail(@lines ? join("\n", @lines) : $report->title);
}

=head2 Reports made for someone else

Staff with C<contribute_as_another_user> choose "Another user" and say how
the report came in (phone call or in person). Core records who entered it
(C<contributed_by>); the channel goes in the report's C<service> field.

=cut

sub report_new_munge_before_insert {
    my ($self, $report) = @_;
    my $c = $self->{c} or return;
    return unless ($report->get_extra_metadata('contributed_as') || '') eq 'another_user';
    my $channel = $c->get_param('irbid_channel') || '';
    $report->service($channel eq 'in_person' ? 'in person' : 'phone');
}

# The line under a report's title says how it came in only for phone and
# in-person reports, in words; core would show "desktop" or "mobile" for
# reports made on the site, untranslated.
sub change_service_text {
    my ($self, $service) = @_;
    return _('a phone call') if $service eq 'phone';
    return _('a visit to the municipality') if $service eq 'in person';
    return '';
}

=head2 I see it too

Signed-in residents can add themselves to a report once ("I see it too",
L<FixMyStreet::App::Controller::SeeItToo>); they are subscribed to its
updates. The count is kept in C<interest_count>, the people in the
C<irbid_seen_by> extra field.

=cut

sub see_it_too { 1 }

=item official_report

Turns on /official-report (FixMyStreet::App::Controller::OfficialReport): a
printable list, or an Excel file, of the unresolved reports in the area shown
on the map, for handing to the municipality. The button is on the map of all
reports (templates/web/irbid/reports/cobrand_stats.html).

=cut

sub official_report { 1 }

=item nearby_distances

While reporting, after the type is picked, residents are shown open reports
of the same type within 50 metres of their pin, with a button to support one
of them instead of sending a duplicate (core's duplicate suggestions;
the button is changed in web/cobrands/irbid/js.js).

=cut

sub nearby_distances { {
    inspector => 1000,
    suggestions => 50,
} }

=item visitor_supported

True if the person looking (signed in or not) has already supported or
seen this report. See FixMyStreet::App::Controller::SeeItToo.

=cut

sub visitor_supported {
    my ($self, $problem) = @_;
    my $c = $self->{c} or return 0;
    require FixMyStreet::App::Controller::SeeItToo;
    return FixMyStreet::App::Controller::SeeItToo->has_supported($c, $problem);
}

sub seen_by {
    my ($self, $problem) = @_;
    return $problem->get_extra_metadata('irbid_seen_by') || [];
}

sub has_seen {
    my ($self, $problem, $user) = @_;
    return 0 unless $user;
    return 1 if $problem->user_id == $user->id;
    return scalar grep { $_ == $user->id } @{ $self->seen_by($problem) };
}

sub admin_pages {
    my $self = shift;
    my $pages = $self->SUPER::admin_pages();
    my $user = $self->{c}->user;
    $pages->{photoreview} = [ _('Photos to review'), 3 ]
        if $user->has_body_permission_to('moderate');
    $pages->{performance} = [ _('Performance'), 4 ]
        if $self->user_can_view_performance;
    $pages->{emergency} = [ _('Emergency mode'), 5 ]
        if $self->user_can_switch_emergency;
    return $pages;
}

# Supervisors of the municipality, and admins.
sub user_can_switch_emergency {
    my $self = shift;
    my $c = $self->{c} or return 0;
    return 0 unless $c->user_exists;
    my $user = $c->user;
    return 1 if $user->is_superuser;
    my $body = $self->body or return 0;
    return 0 unless $user->from_body && $user->from_body->id == $body->id;
    return scalar grep { $_->name eq 'Supervisor' } $user->obj->roles->all;
}

=head2 Performance

C</admin/performance> (L<FixMyStreet::App::Controller::Admin::Performance>)
shows how the pilot's reports were handled against their time limits, for
municipality staff with the C<view_dashboard> permission.

=cut

# Core's dashboard CSV (one body's reports) gets the same time-limit columns.
sub dashboard_export_problems_add_columns {
    my ($self, $csv) = @_;
    $csv->add_csv_columns(
        irbid_sla_hours => 'Time limit (hours)',
        irbid_hours_to_fix => 'Hours to fix',
        irbid_within_limit => 'Fixed within time limit',
        irbid_channel => 'How it was reported',
        interest_count => 'I see it too',
    );
    $csv->csv_extra_data(sub {
        my ($report, $hashref) = @_;
        my $sla = $self->sla_hours($report);
        my $hours;
        if (my $fixed = $hashref->{fixed}) {
            $fixed = DateTime::Format::Pg->parse_datetime($fixed) unless ref $fixed;
            $hours = sprintf('%.1f', ($fixed->epoch - $report->confirmed->epoch) / 3600);
        }
        my $service = $report->service || '';
        return {
            irbid_sla_hours => $sla // '',
            irbid_hours_to_fix => $hours // '',
            irbid_within_limit => (defined $hours && $sla) ? ($hours <= $sla ? 'Yes' : 'No') : '',
            irbid_channel => $service eq 'phone' ? 'Phone' : $service eq 'in person' ? 'In person' : 'Website',
        };
    });
}

sub user_can_view_performance {
    my $self = shift;
    my $user = $self->{c} && $self->{c}->user_exists ? $self->{c}->user : return 0;
    return 1 if $user->is_superuser;
    my $body = $self->body or return 0;
    return $user->from_body && $user->from_body->id == $body->id
        && $user->has_permission_to('view_dashboard', $body->id);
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
    return (0, _('That location is outside the area this site covers (Irbid Qasabah District). Please choose a spot inside it.'));
}

my $pilot_polygons;
sub pilot_polygons {
    my $self = shift;
    return $pilot_polygons if $pilot_polygons;
    my $file = $self->feature('irbid_pilot_area')
        || FixMyStreet->path_to('web/cobrands/irbid/pilot_area.geojson')->stringify;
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
