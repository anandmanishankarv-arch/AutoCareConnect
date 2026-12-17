// Turns Public_Booking__e events into a Contact, a Vehicle and a Booking.
// It runs as the Automated Process user (event triggers do), so it has the access the anonymous guest does not.
// The guest only ever publishes an event; it never touches customer records.
// Bulk safe: a handful of queries and three inserts, however many events arrive together.
public without sharing class PublicBookingProcessor {

    public static final String SOURCE = 'Public page';
    @TestVisible private static Integer dailyCap = 40;
    private static final String LOG_NAME = 'PublicBookingProcessor';

    public static void process(List<Public_Booking__e> events) {
        List<Error_Log__c> errors = new List<Error_Log__c>();

        // 1. Look up everything we need to check, once for the whole batch
        Set<Id> branchIds = new Set<Id>();
        Set<String> regs = new Set<String>();
        Datetime lowest;
        Datetime highest;
        for (Public_Booking__e e : events) {
            Id b = toId(e.Branch_Id__c);
            if (b != null) branchIds.add(b);
            if (e.Registration_No__c != null) regs.add(e.Registration_No__c);
            if (e.Slot__c != null) {
                if (lowest == null || e.Slot__c < lowest) lowest = e.Slot__c;
                if (highest == null || e.Slot__c > highest) highest = e.Slot__c;
            }
        }
        Set<Id> knownBranches = new Map<Id, Branch__c>([SELECT Id FROM Branch__c WHERE Id IN :branchIds]).keySet();
        Set<String> takenRegs = new Set<String>();
        for (Vehicle__c v : [SELECT Registration_No__c FROM Vehicle__c WHERE Registration_No__c IN :regs]) {
            takenRegs.add(v.Registration_No__c);
        }
        List<Booking__c> busy = lowest == null ? new List<Booking__c>() : [
            SELECT Branch__c, Booking_Date_and_Time__c FROM Booking__c
            WHERE Branch__c IN :branchIds AND Status__c != 'Cancelled'
            AND Booking_Date_and_Time__c >= :lowest.addHours(-1) AND Booking_Date_and_Time__c < :highest.addHours(1)
        ];
        Integer room = dailyCap - [SELECT COUNT() FROM Booking__c WHERE Source__c = :SOURCE AND CreatedDate = TODAY];

        // 2. Decide which events are accepted (rules are re-checked here: the page is not trusted)
        List<Public_Booking__e> accepted = new List<Public_Booking__e>();
        for (Public_Booking__e e : events) {
            Id branchId = toId(e.Branch_Id__c);
            String why = null;
            if (e.Slot__c == null || String.isBlank(e.Registration_No__c) || String.isBlank(e.Visitor_Name__c)) {
                why = 'Missing details';
            } else if (branchId == null || !knownBranches.contains(branchId)) {
                why = 'Unknown branch';
            } else if (room <= 0) {
                why = 'Daily limit reached';
            } else if (takenRegs.contains(e.Registration_No__c)) {
                why = 'Registration already exists';
            } else if (isBusy(busy, branchId, e.Slot__c)) {
                why = 'Slot already booked';
            }
            if (why != null) {
                errors.add(ErrorLogger.build(LOG_NAME, null, 'Public booking rejected: ' + why + ' (' + e.Registration_No__c + ')'));
                continue;
            }
            accepted.add(e);
            room--;
            takenRegs.add(e.Registration_No__c);                 // later events in the same batch see it too
            busy.add(new Booking__c(Branch__c = branchId, Booking_Date_and_Time__c = e.Slot__c));
        }

        // 3. Create contacts, then vehicles, then bookings. Clean up half-made chains.
        Database.DMLOptions allowDuplicates = new Database.DMLOptions();
        allowDuplicates.duplicateRuleHeader.allowSave = true;

        List<Contact> contacts = new List<Contact>();
        for (Public_Booking__e e : accepted) {
            String name = e.Visitor_Name__c.trim();
            Integer cut = name.lastIndexOf(' ');
            contacts.add(new Contact(
                FirstName = cut > 0 ? name.substring(0, cut) : null,
                LastName = cut > 0 ? name.substring(cut + 1) : name,
                Phone = e.Phone__c,
                Description = 'Created by the public booking page'));
        }
        Database.SaveResult[] contactRes = Database.insert(contacts, allowDuplicates);

        List<Vehicle__c> vehicles = new List<Vehicle__c>();
        List<Integer> vehicleFor = new List<Integer>();
        for (Integer i = 0; i < accepted.size(); i++) {
            if (contactRes[i].isSuccess()) {
                vehicles.add(new Vehicle__c(Registration_No__c = accepted[i].Registration_No__c, customer__c = contacts[i].Id, Agent_Lookup_Allowed__c = true));
                vehicleFor.add(i);
            } else {
                errors.add(ErrorLogger.build(LOG_NAME, null, 'Contact failed: ' + contactRes[i].getErrors()[0].getMessage()));
            }
        }
        Database.SaveResult[] vehicleRes = Database.insert(vehicles, false);

        List<Booking__c> bookings = new List<Booking__c>();
        List<Integer> bookingFor = new List<Integer>();
        List<Contact> orphanContacts = new List<Contact>();
        for (Integer v = 0; v < vehicles.size(); v++) {
            Integer i = vehicleFor[v];
            if (vehicleRes[v].isSuccess()) {
                bookings.add(new Booking__c(Vehicle__c = vehicles[v].Id, Branch__c = toId(accepted[i].Branch_Id__c),
                    Booking_Date_and_Time__c = accepted[i].Slot__c, Status__c = 'Requested', Source__c = SOURCE));
                bookingFor.add(v);
            } else {
                orphanContacts.add(contacts[i]);
                errors.add(ErrorLogger.build(LOG_NAME, null, 'Vehicle failed: ' + vehicleRes[v].getErrors()[0].getMessage()));
            }
        }
        Database.SaveResult[] bookingRes = Database.insert(bookings, false);
        List<Vehicle__c> orphanVehicles = new List<Vehicle__c>();
        for (Integer b = 0; b < bookings.size(); b++) {
            if (!bookingRes[b].isSuccess()) {
                Integer v = bookingFor[b];
                orphanVehicles.add(vehicles[v]);
                orphanContacts.add(contacts[vehicleFor[v]]);
                errors.add(ErrorLogger.build(LOG_NAME, null, 'Booking failed: ' + bookingRes[b].getErrors()[0].getMessage()));
            }
        }
        delete orphanVehicles;
        delete orphanContacts;
        ErrorLogger.save(errors);
    }

    private static Boolean isBusy(List<Booking__c> busy, Id branchId, Datetime slot) {
        for (Booking__c b : busy) {
            if (b.Branch__c == branchId && b.Booking_Date_and_Time__c >= slot && b.Booking_Date_and_Time__c < slot.addHours(1)) {
                return true;
            }
            if (b.Branch__c == branchId && slot >= b.Booking_Date_and_Time__c && slot < b.Booking_Date_and_Time__c.addHours(1)) {
                return true;
            }
        }
        return false;
    }

    private static Id toId(String value) {
        try {
            return String.isBlank(value) ? null : Id.valueOf(value);
        } catch (Exception e) {
            return null;
        }
    }
}
