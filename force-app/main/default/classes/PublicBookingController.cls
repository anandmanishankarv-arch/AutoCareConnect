// Controller for the public "Book a service" page (Visualforce, served by a Salesforce Site).
//
// Why "without sharing"?  The site's guest user is deliberately given NO access to data.
// This class is the only door in, so it does its own checks: it validates every input,
// never reads existing customer data back to the visitor, and stops at a daily cap.
// It asks for NO email address, so nothing can ever be emailed to a stranger.
public without sharing class PublicBookingController {

    public static final String SOURCE = 'Public page';
    @TestVisible private static Integer dailyCap = 40;

    // What the visitor types
    public String fullName { get; set; }
    public String phone { get; set; }
    public String registrationNo { get; set; }
    public Id branchId { get; set; }
    public String slotDate { get; set; }
    public String slotHour { get; set; }
    public String website { get; set; }       // honeypot: real people never see or fill this

    // What the page shows back
    public String message { get; private set; }
    public Boolean success { get; private set; }

    public PublicBookingController() {
        success = false;
        slotHour = '10';
    }

    // ---- drop-down lists -------------------------------------------------------------
    public List<SelectOption> getBranchOptions() {
        List<SelectOption> opts = new List<SelectOption>{ new SelectOption('', '-- choose a branch --') };
        for (Branch__c b : [SELECT Id, Name FROM Branch__c ORDER BY Name LIMIT 50]) {
            opts.add(new SelectOption(b.Id, b.Name));
        }
        return opts;
    }

    public List<SelectOption> getDateOptions() {
        List<SelectOption> opts = new List<SelectOption>();
        for (Integer i = 1; i <= 7; i++) {
            Date d = Date.today().addDays(i);
            opts.add(new SelectOption(String.valueOf(d), Datetime.newInstance(d, Time.newInstance(12, 0, 0, 0)).format('EEE d MMM yyyy')));
        }
        return opts;
    }

    public List<SelectOption> getHourOptions() {
        List<SelectOption> opts = new List<SelectOption>();
        for (Integer h = 9; h <= 17; h++) {
            opts.add(new SelectOption(String.valueOf(h), (h < 10 ? '0' : '') + h + ':00'));
        }
        return opts;
    }

    // ---- the button -----------------------------------------------------------------
    public PageReference submit() {
        success = false;
        message = null;

        // 1. Bots fill every box. A person never sees this one.
        if (String.isNotBlank(website)) {
            success = true;
            message = 'Thank you. Your booking request has been received.';
            return null;
        }

        // 2. Clean and validate everything the visitor typed
        String name = fullName == null ? '' : fullName.trim();
        String tel = phone == null ? '' : phone.trim();
        String reg = registrationNo == null ? '' : registrationNo.replaceAll('\\s', '').toUpperCase();

        if (!Pattern.matches('^[A-Za-z][A-Za-z .\'-]{1,79}$', name)) {
            return fail('Please enter your name using letters only (2 to 80 characters).');
        }
        if (!Pattern.matches('^[0-9+ -]{8,15}$', tel)) {
            return fail('Please enter a phone number of 8 to 15 digits.');
        }
        if (!Pattern.matches('^[A-Z]{2}[0-9]{2}[A-Z]{1,2}[0-9]{4}$', reg)) {
            return fail('Registration number should look like TS09AB1234.');
        }
        if (branchId == null) {
            return fail('Please choose a branch.');
        }
        Datetime slot = buildSlot();
        if (slot == null || slot < Datetime.now().addHours(1)) {
            return fail('Please choose a date and time in the future.');
        }

        // 3. Daily cap, so the page cannot be used to flood the org
        Integer today = [SELECT COUNT() FROM Booking__c WHERE Source__c = :SOURCE AND CreatedDate = TODAY];
        if (today >= dailyCap) {
            return fail('We have reached today\'s limit for online bookings. Please try again tomorrow.');
        }

        // 4. Branch must exist, slot must be free, vehicle must be new
        if ([SELECT COUNT() FROM Branch__c WHERE Id = :branchId] == 0) {
            return fail('Please choose a branch from the list.');
        }
        Datetime slotEnd = slot.addHours(1);
        if ([SELECT COUNT() FROM Booking__c WHERE Branch__c = :branchId AND Status__c != 'Cancelled'
             AND Booking_Date_and_Time__c >= :slot AND Booking_Date_and_Time__c < :slotEnd] > 0) {
            return fail('Sorry, that slot is already booked. Please pick another time.');
        }
        if ([SELECT COUNT() FROM Vehicle__c WHERE Registration_No__c = :reg] > 0) {
            return fail('That registration number is already in our system. Please use a different one for this demo.');
        }

        // 5. Create contact, vehicle and booking together, or nothing at all
        Savepoint sp = Database.setSavepoint();
        try {
            Integer cut = name.lastIndexOf(' ');
            Contact c = new Contact(
                FirstName = cut > 0 ? name.substring(0, cut) : null,
                LastName = cut > 0 ? name.substring(cut + 1) : name,
                Phone = tel,
                Description = 'Created by the public booking page'
            );
            Database.DMLOptions opts = new Database.DMLOptions();
            opts.duplicateRuleHeader.allowSave = true;
            Database.insert(c, opts);

            Vehicle__c v = new Vehicle__c(Registration_No__c = reg, customer__c = c.Id);
            insert v;

            Booking__c b = new Booking__c(
                Vehicle__c = v.Id, Branch__c = branchId, Booking_Date_and_Time__c = slot,
                Status__c = 'Requested', Source__c = SOURCE);
            insert b;

            String ref = [SELECT Name FROM Booking__c WHERE Id = :b.Id].Name;
            success = true;
            message = 'Thank you, ' + name + '. Your booking ' + ref + ' for ' + reg + ' on '
                + slot.format('EEE d MMM yyyy, HH:mm', 'Asia/Kolkata') + ' (India time) has been received.';
        } catch (Exception e) {
            Database.rollback(sp);
            return fail('Sorry, we could not save your booking. ' + friendly(e));
        }
        return null;
    }

    // ---- helpers --------------------------------------------------------------------
    private Datetime buildSlot() {
        if (String.isBlank(slotDate) || String.isBlank(slotHour) || !slotHour.isNumeric()) {
            return null;
        }
        try {
            Integer hour = Integer.valueOf(slotHour);
            if (hour < 9 || hour > 17) {
                return null;
            }
            Date d = Date.valueOf(slotDate);
            // Slots are in India time (UTC+5:30), whatever time zone the visitor's browser or the site uses
            return Datetime.newInstanceGmt(d.year(), d.month(), d.day(), 0, 0, 0).addMinutes(hour * 60 - 330);
        } catch (Exception e) {
            return null;
        }
    }

    private PageReference fail(String text) {
        success = false;
        message = text;
        return null;
    }

    private static String friendly(Exception e) {
        // Show validation messages (they are written for people); hide anything technical
        return e instanceof DmlException ? e.getDmlMessage(0) : 'Please check your details and try again.';
    }
}
