use utf8;
use FixMyStreet::TestMech;
use FixMyStreet::Cobrand::Irbid;
use FixMyStreet::Gaze;
use mySociety::Locale;
use Test::MockModule;
use Test::MockObject;
use URI;
use Path::Tiny;
use JSON::MaybeXS;
use FixMyStreet::Script::Irbid;
use FixMyStreet::Irbid::Performance;

my $mech = FixMyStreet::TestMech->new;
my $cobrand = FixMyStreet::Cobrand::Irbid->new;

subtest 'pilot area' => sub {
    ok $cobrand->point_in_pilot_area(32.556, 35.850), 'downtown Irbid is inside';
    ok $cobrand->point_in_pilot_area(32.600, 35.880), 'north of the city, inside the district';
    ok $cobrand->point_in_pilot_area(32.560, 35.780), 'west of the city, inside the district';
    ok !$cobrand->point_in_pilot_area(32.620, 35.700), 'far west is outside';
    ok !$cobrand->point_in_pilot_area(32.560, 36.010), 'Ramtha is outside';
    ok !$cobrand->point_in_pilot_area(31.950, 35.930), 'Amman is outside';
};

subtest 'a failed Gaze lookup restores the locale' => sub {
    my $gaze = Test::MockModule->new('mySociety::Gaze');
    $gaze->mock(get_radius_containing_population => sub { die "no network\n" });
    my $fms = Test::MockModule->new('FixMyStreet');
    $fms->mock(test_mode => sub { 0 });

    mySociety::Locale::negotiate_language('ar,Arabic,ar_JO|en-gb,English,en_GB', 'ar');
    mySociety::Locale::gettext_domain('FixMyStreet', 1, FixMyStreet->path_to('locale')->stringify);
    mySociety::Locale::change();
    my $before = _('All reports');
    isnt $before, 'All reports', 'Arabic is in use';
    is FixMyStreet::Gaze::get_radius_containing_population(32.556, 35.85), 10, 'falls back to 10km';
    is _('All reports'), $before, 'still Arabic afterwards';
};

my $body = $mech->create_body_ok(161, 'Greater Irbid Municipality', { cobrand => 'irbid' });
my $other = $mech->create_body_ok(161, 'Yarmouk Water Company', { cobrand => 'irbid' });
my $pothole = $mech->create_contact_ok(body_id => $body->id, category => 'Potholes and road damage', email => 'roads@example.org');
$pothole->set_extra_fields(
    { code => 'irbid_size', description => 'How big is it?', datatype => 'singlevaluelist',
      required => 'true', variable => 'true',
      values => [ { key => 'small', name => 'Small' }, { key => 'large', name => 'Large' } ] },
);
$pothole->update;
$pothole->add_translation_for('category', 'ar', 'حفرة');
# Another body's staff-only category, as in the pilot (for reassignment).
$mech->create_contact_ok(body_id => $other->id, category => 'Drains (Yarmouk Water)', email => 'ywc@example.org', state => 'staff');
$body->add_translation_for('name', 'ar', 'بلدية إربد الكبرى');
$other->add_translation_for('name', 'ar', 'شركة مياه اليرموك');
my $staff = $mech->create_user_ok('coordinator@example.org', name => 'Coordinator', from_body => $body);
my $outsider = $mech->create_user_ok('ywc@example.org', name => 'YWC', from_body => $other);

FixMyStreet::override_config {
    ALLOWED_COBRANDS => 'irbid',
    MAPIT_URL => 'http://mapit.uk/',
    MAPIT_TYPES => ['ZZZ'],
    LANGUAGES => [ 'ar,Arabic,ar_JO', 'en-gb,English,en_GB' ],
    MAP_TYPE => 'Irbid',
}, sub {
    FixMyStreet::Map::reload_allowed_maps();
    subtest 'the map zooms out to the whole district' => sub {
        $mech->get_ok('/around?latitude=32.556&longitude=35.85');
        $mech->content_contains('data-numZoomLevels=9', 'nine zoom levels');
        $mech->content_contains('data-zoomOffset=11', 'starting two levels further out than core');
        $mech->content_contains('data-zoom=6', 'same street-level start as before');
    };

    subtest 'Arabic by default, right to left' => sub {
        $mech->get_ok('/');
        $mech->content_like(qr/<html[^>]* lang="ar" dir="rtl"/);
        $mech->content_contains('base-rtl.css');
    };

    subtest 'start a report with a photo: its location opens the form there' => sub {
        $mech->get_ok('/');
        $mech->content_contains('id="photoForm"', 'the photo box is on the home page');
        $mech->content_contains('أو ابدأ البلاغ بصورة');
        my $file = path(__FILE__)->parent->child('irbid-gps.jpg')->stringify;
        $mech->post('/photo/upload', Content_Type => 'form-data',
            Content => { photo => [ $file, undef, Content_Type => 'image/jpeg' ], get_latlon => 1 });
        my $res = decode_json($mech->content);
        ok $res->{id}, 'photo stored';
        is sprintf('%.3f,%.3f', $res->{lat}, $res->{lon}), '32.556,35.850', 'location read from the photo';
    };

    subtest 'quick report: no account, tapped answers, photo required' => sub {
        # The pilot's single area (the site uses the fake MapIt).
        my $mapit = Test::MockModule->new('FixMyStreet::MapIt');
        $mapit->mock(call => sub {
            my ($url) = @_;
            return { 161 => { id => 161, name => 'Everywhere', type => 'ZZZ' } } if $url eq 'point';
            return $mapit->original('call')->(@_);
        });
        $mech->log_out_ok;
        my $file = path(__FILE__)->parent->child('irbid-gps.jpg')->stringify;
        $mech->post('/photo/upload', Content_Type => 'form-data',
            Content => { photo => [ $file, undef, Content_Type => 'image/jpeg' ] });
        my $photo = decode_json($mech->content)->{id};

        $mech->get_ok('/report/new?latitude=32.556&longitude=35.85');
        $mech->content_contains('أرسل البلاغ', 'one button sends it');
        $mech->content_contains('سجّل الدخول لمتابعة بلاغاتك', 'signing in is offered, not needed');
        $mech->content_lacks('شركة مياه اليرموك', 'no warning about the other bodies');
        $mech->content_lacks('id="form_title"', 'no title to type');

        # The category list and its questions arrive by script; send the
        # fields as the page would.
        my $send = sub {
            my %fields = @_;
            $mech->get_ok('/report/new?latitude=32.556&longitude=35.85');
            my $form = $mech->form_id('mapForm');
            foreach (keys %fields) {
                if (my $input = $form->find_input($_)) { $input->value($fields{$_}) }
                else { $form->push_input(hidden => { name => $_, value => $fields{$_} }) }
            }
            $mech->click_button(name => 'report_anonymously');
        };
        my $json = $mech->get_ok_json('/report/new/category_extras?latitude=32.556&longitude=35.85&category=Potholes+and+road+damage');
        like $json->{category_extra}, qr/ما حجمها؟.*كبيرة/s, 'questions in Arabic, as tap buttons';
        like $json->{category_extra}, qr/class="irbid-choice" name="irbid_size"/, 'radio buttons, not a drop-down';

        my %fields = (category => 'Potholes and road damage', irbid_size => 'large');
        $send->(%fields);
        $mech->content_contains('يرجى إضافة صورة للمشكلة', 'without a photo, is asked for one');

        $send->(%fields, upload_fileid => $photo);
        like $mech->uri->path, qr{^/report/confirmation/}, 'with a photo, it is sent';
        my $report = FixMyStreet::DB->resultset('Problem')->search(undef, { order_by => { -desc => 'id' } })->first;
        is $report->state, 'confirmed', 'on the map straight away';
        ok $report->anonymous, 'anonymous';
        is $report->title, 'حفرة', 'title is the category';
        is $report->detail, 'ما حجمها؟ كبيرة', 'description is the answers';
        is $report->bodies_str, $body->id, 'sent to the municipality';
        ok !$report->bodies_missing, 'not marked as missing the other bodies';
        ok !$cobrand->photo_approved($report), 'its photo still waits for staff';

        my $rid = $report->id;
        unlink glob(FixMyStreet->path_to('web', 'photo', "$rid.*"));
        $mech->get_ok("/report/$rid");
        $mech->content_contains("/photo/$rid.0", 'the person who sent it sees the photo');
        $mech->content_contains('صورتك تظهر لك وحدك الآن');
        $mech->get_ok("/photo/$rid.0.jpeg");
        ok !-e FixMyStreet->path_to('web', 'photo', "$rid.0.jpeg"), 'not cached where anyone could fetch it';

        my $someone = FixMyStreet::TestMech->new;
        $someone->get_ok("/report/$rid");
        $someone->content_lacks("/photo/$rid.0", 'someone else does not');
        $someone->content_contains('لهذا البلاغ صورة تنتظر مراجعة البلدية', 'but is told it is coming');
        $someone->get("/photo/$rid.0.jpeg");
        is $someone->res->code, 404, 'and cannot fetch it';
        $report->delete;

        # Following it by email, still without an account.
        $send->(%fields, upload_fileid => $photo, irbid_follow_email => 'not an email');
        $mech->content_contains('الرجاء التحقق من أن عنوان البريد الإلكتروني صحيح', 'a bad address is refused');
        $mech->clear_emails_ok;
        $send->(%fields, upload_fileid => $photo, irbid_follow_email => ' Follower@Example.org ');
        like $mech->uri->path, qr{^/report/confirmation/}, 'sent';
        $mech->content_contains('اضغط على الرابط فيها لتصلك تحديثات هذا البلاغ', 'told to check their email');
        my $followed = FixMyStreet::DB->resultset('Problem')->search(undef, { order_by => { -desc => 'id' } })->first;
        ok $followed->anonymous, 'the report stays anonymous';
        isnt $followed->user->email, 'follower@example.org', 'and is not under their address';
        my $alert = FixMyStreet::DB->resultset('Alert')->search({
            alert_type => 'new_updates', parameter => $followed->id })->first;
        is $alert->user->email, 'follower@example.org';
        ok !$alert->confirmed, 'not until they click the link';
        my $email = $mech->get_email;
        is $email->header('To'), 'follower@example.org';
        like $mech->get_text_body_from_email($email), qr/رقم @{[ $followed->id ]}/, 'Arabic email naming the report';
        my $link = $mech->get_link_from_email($email);
        $mech->get_ok($link);
        $alert->discard_changes;
        ok $alert->confirmed, 'confirmed by the link';
        $alert->delete;
        $followed->delete;
    };

    subtest 'category body names are translated with the right body' => sub {
        # Core joined each category's body translation on the category's own
        # id (FixMyStreet::DB::Result::Contact, translation_body).
        # (a new category, so its id is not also its body's id)
        my $extra = $mech->create_contact_ok(body_id => $body->id, category => 'Name check', email => 'n@example.org');
        my $c = Test::MockObject->new->mock(user_exists => sub { 0 });
        FixMyStreet::DB->schema->lang('ar');
        my @contacts = FixMyStreet::DB->resultset('Contact')->for_new_reports($c,
            { $body->id => $body, $other->id => $other })->all;
        is $_->body->name, 'بلدية إربد الكبرى', $_->category foreach @contacts;
        is scalar @contacts, 2, 'both resident categories checked';
        $extra->delete;
        my $mapit = Test::MockModule->new('FixMyStreet::MapIt');
        $mapit->mock(call => sub { { 161 => { id => 161, name => 'Everywhere', type => 'ZZZ' } } });
        my $json = $mech->get_ok_json('/report/new/category_extras?latitude=32.556&longitude=35.85&category=Potholes+and+road+damage');
        is_deeply $json->{bodies}, [ 'بلدية إربد الكبرى' ];
    };

    subtest '/reports goes to the municipality' => sub {
        $mech->get('/reports');
        like $mech->uri->path, qr{^/reports/};
        unlike $mech->uri->path, qr{Everywhere};
    };

    subtest 'admin is open to municipality staff only' => sub {
        ok $cobrand->admin_allow_user($staff), 'municipality staff';
        ok !$cobrand->admin_allow_user($outsider), 'staff of another body';
    };

    my $resident = $mech->create_user_ok('resident@example.org', name => 'Resident');
    my ($report) = $mech->create_problems_for_body(1, $body->id, 'Pothole', {
        cobrand => 'irbid', category => 'Potholes and road damage', user => $resident,
        latitude => 32.556, longitude => 35.85, areas => ',161,', lang => 'ar',
    });
    my $id = $report->id;
    $staff->user_body_permissions->create({ body => $body, permission_type => $_ })
        foreach qw(moderate report_inspect report_edit);

    subtest 'photos are held until staff approve them' => sub {
        ok !$cobrand->photo_approved($report), 'new photo is not approved';
        $mech->log_out_ok;
        $mech->get_ok("/report/$id");
        $mech->content_lacks("/photo/$id.0", 'public does not see it');
        # (web/photo is a disk cache served as static files; clear any left by a dev server)
        unlink glob(FixMyStreet->path_to('web', 'photo', "$id.*"));
        $mech->get("/photo/$id.0.jpeg");
        is $mech->res->code, 404, 'and cannot fetch it';

        $mech->log_in_ok($outsider->email);
        $mech->get('/admin/photoreview');
        isnt $mech->res->code, 200, 'other bodies cannot review photos';

        $mech->log_in_ok($staff->email);
        $mech->get_ok("/report/$id");
        $mech->content_contains("/photo/$id.0", 'staff see it');
        ok !$cobrand->photo_cacheable($report), 'not saved to web/photo, where the public could fetch it';
        $mech->get_ok('/admin/photoreview');
        $mech->content_contains("/report/$id");
        $mech->submit_form_ok({ with_fields => { approve => "problem:$id" } });
        $report->discard_changes;
        ok $cobrand->photo_approved($report), 'approved';
        ok $cobrand->photo_cacheable($report), 'can be cached now';
        $mech->log_out_ok;
        $mech->get_ok("/report/$id");
        $mech->content_contains("/photo/$id.0", 'now public');
    };

    subtest 'fixed needs an after photo, rejected needs a reason' => sub {
        $mech->log_in_ok($staff->email);
        $mech->get_ok("/report/$id");
        $mech->submit_form_ok({ form_id => 'form_update_form', with_fields => { state => 'fixed - council', update => 'Done' } });
        $mech->content_contains('صورة «بعد الإصلاح»', 'asked for an after photo (in Arabic)');
        $report->discard_changes;
        is $report->state, 'confirmed', 'not marked fixed';

        $mech->get_ok("/report/$id");
        $mech->submit_form_ok({ form_id => 'form_update_form', with_fields => { state => 'not responsible', update => '' } });
        $mech->content_contains('سبب رفض البلاغ', 'asked for a reason (in Arabic)');
        $report->discard_changes;
        is $report->state, 'confirmed', 'not rejected';

        $mech->get_ok("/report/$id");
        $mech->submit_form_ok({ form_id => 'form_update_form', with_fields => { state => 'investigating', update => 'Looking' } });
        $report->discard_changes;
        is $report->state, 'investigating', 'other changes are fine';
    };

    subtest 'I see it too' => sub {
        $mech->log_out_ok;
        $mech->get_ok("/report/$id");
        $mech->content_contains("/seeit/$id");
        $mech->content_contains('أؤيد البلاغ – المشكلة قائمة');
        foreach (1, 2) {
            $mech->get_ok("/report/$id");
            $mech->submit_form_ok({ form_id => 'irbid-seen-form' }) if $_ == 1;
        }
        like $mech->uri->path, qr{^/report/$id}, 'no sign-in needed';
        $mech->content_contains('تم احتساب تأييدك');
        $mech->content_lacks('irbid-seen-form', 'cannot support twice from the same browser');
        $report->discard_changes;
        is $report->interest_count, 1, 'anonymous support counted';
        is $report->get_extra_metadata('irbid_anon_support'), 1;
        $mech->post("/seeit/$id", { token => 'wrong' });
        $report->discard_changes;
        is $report->interest_count, 1, 'a bad token is refused';

        my $other_resident = $mech->create_user_ok('neighbour@example.org', name => 'Neighbour');
        $mech->log_in_ok($other_resident->email);
        foreach (1, 2) {
            $mech->get_ok("/report/$id");
            $mech->submit_form_ok({ form_id => 'irbid-seen-form' }) if $_ == 1;
        }
        $mech->post("/seeit/$id", { token => 'wrong' });
        $report->discard_changes;
        is $report->interest_count, 2, 'signed-in support counted once, on top of the anonymous one';
        is_deeply $cobrand->seen_by($report), [ $other_resident->id ];
        ok $other_resident->alerts->search({ alert_type => 'new_updates', parameter => $id })->count, 'subscribed';

        $mech->log_in_ok($resident->email);
        $mech->get_ok("/report/$id");
        $mech->content_lacks('irbid-seen-form', 'reporter is not asked');
    };

    subtest 'time limit must be whole hours' => sub {
        my $contact = FixMyStreet::DB->resultset('Contact')->find({ body_id => $body->id, category => 'Potholes and road damage' });
        foreach ([ '48', 0 ], [ '', 0 ], [ 'abc', 1 ], [ '1.5', 1 ], [ '-3', 1 ]) {
            my ($value, $bad) = @$_;
            $contact->set_extra_metadata(irbid_sla_hours => $value);
            my $errors = {};
            $cobrand->contact_extra_fields_validation($contact, $errors);
            is !!$errors->{irbid_sla_hours}, !!$bad, "'$value'";
        }
    };

    subtest 'language switch links, including by IP address' => sub {
        my $c = Test::MockObject->new;
        my $uri;
        $c->mock(req => sub { Test::MockObject->new->mock(uri => sub { URI->new($uri) }) });
        local $cobrand->{c} = $c;
        $uri = 'https://irbid.example/report/1';
        is $cobrand->language_switch_url('en'), 'https://en.irbid.example/report/1';
        $uri = 'https://en.irbid.example/around?x=1';
        is $cobrand->language_switch_url('ar'), 'https://ar.irbid.example/around?x=1';
        $uri = 'http://192.168.1.5:8080/';
        is $cobrand->language_switch_url('en'), 'http://en.192.168.1.5.nip.io:8080/', 'a phone on the Wi-Fi';
        $uri = 'http://en.192.168.1.5.nip.io:8080/';
        is $cobrand->language_switch_url('ar'), 'http://ar.192.168.1.5.nip.io:8080/';
    };

    subtest 'reports made by phone or in person' => sub {
        my $c = Test::MockObject->new;
        my %param;
        $c->mock(get_param => sub { $param{$_[1]} });
        local $cobrand->{c} = $c;
        my $r = FixMyStreet::DB->resultset('Problem')->new({});
        $cobrand->report_new_munge_before_insert($r);
        ok !$r->service, 'not changed for normal reports';
        $r->set_extra_metadata(contributed_as => 'another_user');
        $cobrand->report_new_munge_before_insert($r);
        is $r->service, 'phone', 'phone by default';
        $param{irbid_channel} = 'in_person';
        $cobrand->report_new_munge_before_insert($r);
        is $r->service, 'in person';
    };

    subtest 'municipality staff keep their rights on reports passed to another body' => sub {
        my ($p) = $mech->create_problems_for_body(1, $other->id, 'Passed on', {
            category => 'Potholes and road damage', cobrand => 'irbid' });
        FixMyStreet::DB->schema->cobrand($cobrand);
        ok $staff->has_permission_to('report_inspect', $p->bodies_str_ids), 'coordinator can still inspect it';
        ok !$outsider->has_permission_to('report_inspect', $p->bodies_str_ids), 'no rights added for anyone else';
        $mech->log_in_ok($staff->email);
        $mech->get_ok('/report/' . $p->id);
        $mech->content_contains('report_inspect_form', 'the staff form is shown');
        my $perm = $staff->user_body_permissions->create({ body => $body, permission_type => 'template_edit' });
        $mech->get_ok('/admin/templates', 'the admin templates page still works');
        is $mech->uri->path, '/admin/templates/' . $body->id, '... and goes to the municipality';
        $perm->delete;
        $mech->log_out_ok;
        $p->delete;
    };

    subtest 'data retention: two years' => sub {
        use_ok 'FixMyStreet::Script::Inactive';
        my $old = DateTime->now->subtract(months => 25);
        my ($p) = $mech->create_problems_for_body(1, $body->id, 'Old', {
            category => 'Potholes and road damage', cobrand => 'irbid', state => 'fixed - council',
            name => 'Sara', lastupdate => $old, dt => $old });
        my $u = $mech->create_user_ok('old-resident@example.org', name => 'Old');
        $u->update({ last_active => DateTime->now->subtract(months => 23, days => 5) });
        $mech->clear_emails_ok;
        FixMyStreet::Script::Inactive->new(anonymize => '24m', cobrand => 'irbid')->reports;
        $p->discard_changes;
        is $p->name, '', 'name removed from a report fixed over two years ago';
        ok $p->anonymous, 'shown without a name';
        FixMyStreet::Script::Inactive->new(anonymize => 24, email => 23, base_cobrand => do {
            my $cb = FixMyStreet::Cobrand::Irbid->new; $cb->set_lang_and_domain('ar', 1); $cb })->users;
        my $email = $mech->get_email;
        like $email->header('Subject'), qr/\x{0628}\x{0644}\x{0651}\x{063A}/, 'warning email names the site in Arabic';
        $p->delete;
    };

    subtest 'the line under a report says how it came in, in words' => sub {
        my ($p) = $mech->create_problems_for_body(1, $body->id, 'Channel', {
            category => 'Potholes and road damage', cobrand => 'irbid', service => 'desktop', name => 'Sara' });
        $mech->get_ok('/report/' . $p->id);
        my ($meta) = $mech->content =~ m{<p class="report_meta_info">(.*?)</p>}s;
        ok $meta && $meta !~ /desktop|\x{0639}\x{0628}\x{0631}/, 'no "desktop" or "via" for a report made on the site'
            or diag $meta // $mech->content;
        $p->update({ service => 'phone' });
        $mech->get_ok('/report/' . $p->id);
        $mech->content_contains('عبر مكالمة هاتفية', 'phone, in Arabic');
        $p->update({ service => 'in person' });
        $mech->get_ok('/report/' . $p->id);
        $mech->content_contains('عبر زيارة إلى البلدية', 'in person, in Arabic');
        $p->delete;
    };

    subtest 'workflow job' => sub {
        my $waste = $mech->create_contact_ok(body_id => $body->id, category => 'Waste piles', email => 'waste@example.org');
        $waste->set_extra_metadata(irbid_sla_hours => 48);
        $waste->update;
        my %role = map {
            $_ => FixMyStreet::DB->resultset('Role')->create({ body => $body, name => $_, permissions => [] })
        } qw(Coordinator Supervisor);
        $staff->add_to_roles($role{Coordinator});
        my $supervisor = $mech->create_user_ok('supervisor@example.org', name => 'Supervisor', from_body => $body);
        $supervisor->add_to_roles($role{Supervisor});
        my $updates = $mech->create_user_ok('updates@example.org', name => 'GIM', from_body => $body);
        $body->update({ comment_user_id => $updates->id });

        my $now = DateTime->now(time_zone => FixMyStreet->local_time_zone);
        my %p;
        foreach ([ young => 10 ], [ late => 50 ], [ very_late => 80 ]) {
            my ($name, $hours) = @$_;
            ($p{$name}) = $mech->create_problems_for_body(1, $body->id, $name, {
                cobrand => 'irbid', category => 'Waste piles', user => $resident,
                dt => $now->clone->subtract(hours => $hours), lang => 'ar',
            });
        }
        $mech->clear_emails_ok;
        FixMyStreet::Script::Irbid->new(commit => 1)->run;
        my @emails = $mech->get_email;
        is @emails, 2, 'one email to coordinators, one to supervisors';
        my ($to_coord) = grep { $_->header('To') =~ /coordinator\@/ } @emails;
        my ($to_super) = grep { $_->header('To') =~ /supervisor\@/ } @emails;
        my $text = $mech->get_text_body_from_email($to_coord);
        like $text, qr{/report/@{[ $p{late}->id ]}\b}, 'late report to coordinator';
        like $text, qr{/report/@{[ $p{very_late}->id ]}\b}, 'very late report to coordinator';
        unlike $text, qr{/report/@{[ $p{young}->id ]}\b}, 'young report not included';
        $text = $mech->get_text_body_from_email($to_super);
        like $text, qr{/report/@{[ $p{very_late}->id ]}\b}, 'very late report escalated';
        unlike $text, qr{/report/@{[ $p{late}->id ]}\b}, 'late report not escalated yet';

        $mech->clear_emails_ok;
        FixMyStreet::Script::Irbid->new(commit => 1)->run;
        $mech->email_count_is(0, 'nothing sent twice');

        # Staff mark a report fixed: the reporter is asked straight away.
        my $fixed = $p{young};
        $mech->create_comment_for_problem($fixed, $staff, 'Coordinator', 'Fixed', 'f', 'confirmed', 'fixed - council');
        $fixed->update({ state => 'fixed - council', lastupdate => \'current_timestamp' });
        FixMyStreet::Script::Irbid->new(commit => 1)->run;
        my $email = $mech->get_email;
        like $email->header('To'), qr/\Q@{[ $resident->email ]}\E/, 'questionnaire to the reporter';
        like $mech->get_text_body_from_email($email), qr{/Q/}, 'with the questionnaire link';
        $mech->clear_emails_ok;
        FixMyStreet::Script::Irbid->new(commit => 1)->run;
        $mech->email_count_is(0, 'asked only once');

        # Two weeks later it is closed.
        FixMyStreet::Script::Irbid->new(commit => 1, now => $now->clone->add(days => 13))->run;
        $fixed->discard_changes;
        is $fixed->state, 'fixed - council', 'not closed after 13 days';
        FixMyStreet::Script::Irbid->new(commit => 1, now => $now->clone->add(days => 15))->run;
        $fixed->discard_changes;
        is $fixed->state, 'closed', 'closed after 15 days';
        my $closing = $fixed->comments->search({}, { order_by => { -desc => 'id' } })->first;
        is $closing->user_id, $updates->id, 'by the municipality';
        is $closing->problem_state, 'closed';
    };

    subtest 'performance' => sub {
        my $now = DateTime->now(time_zone => FixMyStreet->local_time_zone);
        my $contact = FixMyStreet::DB->resultset('Contact')->find({ body_id => $body->id, category => 'Waste piles' });
        $contact->set_extra_metadata(irbid_category_key => 'waste');
        $contact->update;
        my $ywc_waste = $mech->create_contact_ok(body_id => $other->id, category => 'Waste piles (YWC)', email => 'w@example.org');
        $ywc_waste->set_extra_metadata(irbid_category_key => 'waste', irbid_sla_hours => 48);
        $ywc_waste->update;

        # Fixed in 10 hours (within 48), fixed in 60 hours (late), one passed
        # to another body and still open, one by phone.
        my @p = map {
            my ($fixed_after, $body_id, $category, $service) = @$_;
            my ($p) = $mech->create_problems_for_body(1, $body_id, 'Perf', {
                cobrand => 'irbid', category => $category, user => $resident,
                dt => $now->clone->subtract(days => 20), service => $service // '',
            });
            if ($fixed_after) {
                $mech->create_comment_for_problem($p, $staff, 'Coordinator', 'Fixed', 'f', 'confirmed', 'fixed - council',
                    { confirmed => $p->confirmed->clone->add(hours => $fixed_after) });
                $p->update({ state => 'fixed - council' });
            }
            $p;
        } ([ 10, $body->id, 'Waste piles' ], [ 60, $body->id, 'Waste piles' ],
           [ undef, $other->id, 'Waste piles (YWC)' ], [ undef, $body->id, 'Waste piles', 'phone' ]);

        my $perf = FixMyStreet::Irbid::Performance->new(
            cobrand => $cobrand, start => $now->clone->subtract(days => 21)->ymd, end => $now->clone->subtract(days => 19)->ymd,
        );
        my $s = $perf->summary;
        my ($waste) = grep { $_->{key} eq 'waste' } @{ $s->{categories} };
        is $waste->{received}, 4, 'both bodies\' waste categories counted together';
        is $waste->{fixed}, 2;
        is $waste->{within_limit}, 1;
        is $waste->{within_limit_pct}, 50;
        is $waste->{median_hours_to_fix}, 35;
        is $waste->{overdue}, 2, 'open for 20 days against 48 hours';
        is $s->{channels}{phone}, 1, 'phone report';
        my %bodies = map { $_->{name} => $_->{received} } @{ $s->{bodies} };
        # (named in the language of the last page loaded)
        is $bodies{'Yarmouk Water Company'} // $bodies{'شركة مياه اليرموك'}, 1, 'report with another body included';

        $mech->log_in_ok($outsider->email);
        $mech->get('/admin/performance');
        isnt $mech->res->code, 200, 'other bodies cannot see it';

        $staff->user_body_permissions->create({ body => $body, permission_type => 'view_dashboard' });
        $mech->log_in_ok($staff->email);
        $mech->get_ok('/admin/performance');
        $mech->get_ok('/admin/performance?print=1');
        $mech->get_ok('/admin/performance?format=csv&period=last30');
        like $mech->res->header('Content-Disposition'), qr/attachment; filename="irbid-reports-/;
        my $csv = $mech->content;
        like $csv, qr/^\x{FEFF}/, 'starts with a byte order mark';
        ok( (grep { /,48,/ } split /\n/, $csv), 'has the time limit column');
    };

    subtest 'duplicates within 50 metres are offered for support' => sub {
        is $cobrand->nearby_distances->{suggestions}, 50;
        my ($p) = $mech->create_problems_for_body(1, $body->id, 'Near', {
            category => 'Pothole', cobrand => 'irbid', latitude => 32.5560, longitude => 35.8500 });
        my $json = sub {
            my ($lat, $lon) = @_;
            $mech->get_ok("/around/nearby?latitude=$lat&longitude=$lon&filter_category=Pothole&mode=suggestions");
            return $mech->content;
        };
        like $json->(32.5562, 35.8502), qr/"pins":\[\[.*\b@{[ $p->id ]}\b/, 'about 30 metres away: offered';
        unlike $json->(32.5575, 35.8512), qr/\b@{[ $p->id ]}\b/, 'about 200 metres away: not offered';
        $mech->get_ok('/report/new?latitude=32.5562&longitude=35.8502');
        $mech->content_contains('على بُعد 50 متراً');
        $p->delete;
    };

    subtest 'offline page: tap the type, no typing' => sub {
        $mech->get_ok('/offline/fallback');
        $mech->content_contains('لا يوجد اتصال الآن');
        $mech->content_contains('name="irbid_offline_type"');
        $mech->content_contains('value="حفرة"', 'the category names, as on the report form');
        $mech->content_lacks('Summarise the problem', 'no title to type');
        $mech->content_contains('احفظه على هاتفي');
        $mech->get_ok('/offline/drafts');
        $mech->content_contains('بلاغات تنتظر الإرسال');
        $mech->get_ok('/');
        $mech->content_contains('لديك بلاغ محفوظ على هاتفك', 'continue box translated');
    };

    subtest 'emergency mode' => sub {
        my $mapit = Test::MockModule->new('FixMyStreet::MapIt');
        $mapit->mock(call => sub {
            my ($url) = @_;
            return { 161 => { id => 161, name => 'Everywhere', type => 'ZZZ' } } if $url eq 'point';
            return $mapit->original('call')->(@_);
        });
        my $flood = $mech->create_contact_ok(body_id => $body->id, category => 'Emergency: flooding', email => 'emergency@example.org');
        $flood->set_extra_metadata(irbid_emergency => 1);
        $flood->update;
        $flood->add_translation_for('category', 'ar', 'طارئ: فيضان');
        my $categories = sub {
            $mech->get_ok('/report/new/ajax?latitude=32.556&longitude=35.85');
            return decode_json($mech->content)->{category};
        };
        my $send = sub {
            $mech->get_ok('/report/new?latitude=32.556&longitude=35.85');
            my $form = $mech->form_id('mapForm');
            my %f = (category => 'Emergency: flooding', @_);
            foreach (keys %f) {
                if (my $input = $form->find_input($_)) { $input->value($f{$_}) }
                else { $form->push_input(hidden => { name => $_, value => $f{$_} }) }
            }
            $mech->click_button(name => 'report_anonymously');
        };

        $mech->log_out_ok;
        unlike $categories->(), qr/طارئ: فيضان/, 'off: residents are not offered the emergency types';
        $send->();
        unlike $mech->uri->path, qr{^/report/confirmation/}, 'and cannot send one';
        $mech->get_ok('/');
        $mech->content_lacks('irbid-emergency', 'no banner');
        $mech->get_ok('/emergency');
        $mech->content_contains('لا توجد حالة طوارئ حالياً');

        $mech->log_in_ok($staff->email);
        $mech->get('/admin/emergency');
        is $mech->res->code, 404, 'coordinators do not get the page';
        my $role = FixMyStreet::DB->resultset('Role')->find_or_create({ body_id => $body->id, name => 'Supervisor', permissions => [ 'moderate' ] });
        my $supervisor = $mech->create_user_ok('emergency-supervisor@example.org', name => 'Sup', from_body => $body);
        $supervisor->add_to_roles($role);
        $mech->log_in_ok($supervisor->email);
        $mech->get_ok('/admin/emergency');
        $mech->content_contains('طارئ: فيضان', 'lists the emergency types');
        $mech->submit_form_ok({ with_fields => { message_ar => 'أمطار غزيرة', message_en => 'Heavy rain' }, button => 'on' });
        $mech->content_contains('وضع الطوارئ مُفعّل');
        ok( FixMyStreet::DB->resultset('AdminLog')->search({ action => 'emergency_on' })->count, 'logged');

        $mech->log_out_ok;
        $mech->get_ok('/');
        $mech->content_contains('أمطار غزيرة', 'banner with the message');
        $mech->content_contains('911');
        $mech->get_ok('/report/new?latitude=32.556&longitude=35.85');
        like $mech->content, qr/طارئ: فيضان.*حفرة/s, 'on: emergency types come first';
        $send->(irbid_passable => 'no');
        like $mech->uri->path, qr{^/report/confirmation/}, 'sent without a photo';
        my $report = FixMyStreet::DB->resultset('Problem')->search(undef, { order_by => { -desc => 'id' } })->first;
        is $report->category, 'Emergency: flooding';
        $mech->get_ok('/emergency');
        $mech->content_contains('أمطار غزيرة');
        $mech->content_contains('href="' . $report->url . '"', 'listed on the light page');
        $mech->content_lacks('OpenLayers', 'no map on the light page');
        $send->(category => 'Potholes and road damage', irbid_size => 'large');
        $mech->content_contains('يرجى إضافة صورة للمشكلة', 'other types still need a photo');

        $mech->log_in_ok($supervisor->email);
        $mech->get_ok('/admin/emergency');
        $mech->submit_form_ok({ button => 'off' });
        $mech->content_contains('وضع الطوارئ متوقف');
        $mech->log_out_ok;
        $mech->get_ok('/');
        $mech->content_lacks('أمطار غزيرة', 'banner gone');
        $report->delete;
        $flood->delete;
        $body->unset_extra_metadata('irbid_emergency');
        $body->update;
    };

    subtest 'official report of unresolved problems' => sub {
        $mech->log_out_ok;
        my ($open) = $mech->create_problems_for_body(1, $body->id, 'Still open', {
            category => 'Pothole', cobrand => 'irbid', latitude => 32.5560, longitude => 35.8500,
            detail => 'ما حجمها؟ كبيرة', name => 'Secret Name' });
        my ($far) = $mech->create_problems_for_body(1, $body->id, 'Far away', {
            category => 'Pothole', cobrand => 'irbid', latitude => 32.6000, longitude => 35.9000 });
        my ($fixed) = $mech->create_problems_for_body(1, $body->id, 'Fixed one', {
            category => 'Pothole', cobrand => 'irbid', latitude => 32.5561, longitude => 35.8501, state => 'fixed - council' });
        my ($hidden) = $mech->create_problems_for_body(1, $body->id, 'Private one', {
            category => 'Pothole', cobrand => 'irbid', latitude => 32.5561, longitude => 35.8501, non_public => 1 });

        $mech->get_ok('/reports');
        $mech->content_contains('/official-report');
        $mech->content_contains('تصدير التقرير (PDF)');

        my $bbox = 'bbox=35.84,32.55,35.86,32.56';
        $mech->get_ok("/official-report?$bbox");
        $mech->content_contains('تقرير بالمشكلات غير المحلولة');
        $mech->content_contains('المنطقة الظاهرة على الخريطة');
        $mech->content_contains('ما حجمها؟ كبيرة');
        $mech->content_contains('>' . $open->id . '<', 'open report listed');
        $mech->content_lacks('>' . $far->id . '<', 'outside the area');
        $mech->content_lacks('>' . $fixed->id . '<', 'fixed reports left out');
        $mech->content_lacks('>' . $hidden->id . '<', 'private reports left out');
        $mech->content_lacks('Secret Name', 'no reporter names');
        $mech->content_contains('اسم المستلم', 'space to sign on receipt');

        $mech->get_ok("/official-report?$bbox&filter_category=Drain");
        $mech->content_lacks('>' . $open->id . '<', 'category filter');

        $mech->get_ok("/official-report?$bbox&format=csv");
        like $mech->res->header('Content-Disposition'), qr/attachment; filename="irbid-unresolved-/;
        my $csv = $mech->content;
        like $csv, qr/^\x{FEFF}"رقم البلاغ"/, 'Arabic headings, readable by Excel';
        like $csv, qr/^@{[ $open->id ]},/m;
        unlike $csv, qr/Secret Name/;

        $mech->get_ok('/official-report?bbox=1,2,3');
        $mech->content_contains('كامل المنطقة', 'a bad area means the whole site');
        $_->delete for $open, $far, $fixed, $hidden;
    };
};

done_testing();
