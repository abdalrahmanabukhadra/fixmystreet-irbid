use FixMyStreet::TestMech;
use FixMyStreet::Cobrand::Irbid;
use FixMyStreet::Gaze;
use mySociety::Locale;
use Test::MockModule;

my $mech = FixMyStreet::TestMech->new;
my $cobrand = FixMyStreet::Cobrand::Irbid->new;

subtest 'pilot area' => sub {
    ok $cobrand->point_in_pilot_area(32.556, 35.850), 'downtown Irbid is inside';
    ok !$cobrand->point_in_pilot_area(32.620, 35.700), 'far west is outside';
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
$mech->create_contact_ok(body_id => $body->id, category => 'Potholes and road damage', email => 'roads@example.org');
my $staff = $mech->create_user_ok('coordinator@example.org', name => 'Coordinator', from_body => $body);
my $outsider = $mech->create_user_ok('ywc@example.org', name => 'YWC', from_body => $other);

FixMyStreet::override_config {
    ALLOWED_COBRANDS => 'irbid',
    MAPIT_URL => 'http://mapit.uk/',
    MAPIT_TYPES => ['ZZZ'],
    LANGUAGES => [ 'ar,Arabic,ar_JO', 'en-gb,English,en_GB' ],
}, sub {
    subtest 'Arabic by default, right to left' => sub {
        $mech->get_ok('/');
        $mech->content_like(qr/<html[^>]* lang="ar" dir="rtl"/);
        $mech->content_contains('base-rtl.css');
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
};

done_testing();
