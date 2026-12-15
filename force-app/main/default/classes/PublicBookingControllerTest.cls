@IsTest
private class PublicBookingControllerTest {

    @TestSetup
    static void setup() {
        insert new Branch__c(Name = 'Test Branch', City__c = 'Hyderabad');
    }

    private static PublicBookingController filled() {
        PublicBookingController c = new PublicBookingController();
        c.fullName = 'Asha Kumar';
        c.phone = '9876543210';
        c.registrationNo = 'ts09 ab 1234';
        c.branchId = [SELECT Id FROM Branch__c LIMIT 1].Id;
        c.slotDate = String.valueOf(Date.today().addDays(3));
        c.slotHour = '11';
        return c;
    }

    @IsTest
    static void validRequestCreatesContactVehicleAndBooking() {
        PublicBookingController c = filled();
        c.submit();
        System.assert(c.success, c.message);
        System.assert(c.message.contains('TS09AB1234'), 'registration is cleaned up: ' + c.message);
        Booking__c b = [SELECT Source__c, Status__c, Vehicle__r.Registration_No__c, Vehicle__r.customer__r.LastName,
                               Vehicle__r.customer__r.Email FROM Booking__c];
        System.assertEquals('Public page', b.Source__c);
        System.assertEquals('Requested', b.Status__c);
        System.assertEquals('TS09AB1234', b.Vehicle__r.Registration_No__c);
        System.assertEquals('Kumar', b.Vehicle__r.customer__r.LastName);
        System.assertEquals(null, b.Vehicle__r.customer__r.Email, 'no email is ever collected');
    }

    @IsTest
    static void slotIsStoredInIndiaTime() {
        PublicBookingController c = filled();
        c.slotHour = '10';
        c.submit();
        Datetime stored = [SELECT Booking_Date_and_Time__c FROM Booking__c].Booking_Date_and_Time__c;
        System.assertEquals('10:00', stored.format('HH:mm', 'Asia/Kolkata'));
    }

    @IsTest
    static void honeypotCreatesNothing() {
        PublicBookingController c = filled();
        c.website = 'http://spam.example';
        c.submit();
        System.assertEquals(0, [SELECT COUNT() FROM Booking__c]);
        System.assertEquals(0, [SELECT COUNT() FROM Contact]);
    }

    @IsTest
    static void badInputIsRejected() {
        for (String field : new List<String>{ 'name', 'phone', 'reg', 'branch', 'date' }) {
            PublicBookingController c = filled();
            if (field == 'name') c.fullName = '<script>alert(1)</script>';
            if (field == 'phone') c.phone = 'call me';
            if (field == 'reg') c.registrationNo = 'HELLO';
            if (field == 'branch') c.branchId = null;
            if (field == 'date') c.slotDate = String.valueOf(Date.today().addDays(-2));
            c.submit();
            System.assert(!c.success, field + ' should be rejected');
        }
        System.assertEquals(0, [SELECT COUNT() FROM Booking__c]);
    }

    @IsTest
    static void takenSlotIsRejected() {
        PublicBookingController first = filled();
        first.submit();
        PublicBookingController second = filled();
        second.registrationNo = 'TS09AB5678';
        second.submit();
        System.assert(!second.success);
        System.assert(second.message.contains('already booked'), second.message);
        System.assertEquals(1, [SELECT COUNT() FROM Booking__c]);
    }

    @IsTest
    static void existingRegistrationIsRejected() {
        filled().submit();
        PublicBookingController again = filled();
        again.slotHour = '15';
        again.submit();
        System.assert(!again.success);
        System.assert(again.message.contains('already in our system'), again.message);
    }

    @IsTest
    static void dailyCapStopsFurtherBookings() {
        PublicBookingController.dailyCap = 1;
        filled().submit();
        PublicBookingController second = filled();
        second.registrationNo = 'TS09AB5678';
        second.slotHour = '15';
        second.submit();
        System.assert(!second.success);
        System.assert(second.message.contains('limit'), second.message);
    }

    @IsTest
    static void dropDownListsAreFilled() {
        PublicBookingController c = new PublicBookingController();
        System.assertEquals(2, c.getBranchOptions().size(), 'placeholder plus one branch');
        System.assertEquals(7, c.getDateOptions().size());
        System.assertEquals(9, c.getHourOptions().size());
    }
}
