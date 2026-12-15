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

    // A booking that already exists in the branch at the same time as filled() asks for
    private static void existingBookingAtTheSameSlot(String source) {
        PublicBookingController c = filled();
        Vehicle__c v = new Vehicle__c(Registration_No__c = 'TS09ZZ0001');
        insert v;
        insert new Booking__c(Vehicle__c = v.Id, Branch__c = c.branchId, Status__c = 'Requested', Source__c = source,
            Booking_Date_and_Time__c = Datetime.newInstanceGmt(Date.today().addDays(3), Time.newInstance(0, 0, 0, 0)).addMinutes(11 * 60 - 330));
    }

    @IsTest
    static void validRequestIsHandedToTheSystemAndBecomesABooking() {
        PublicBookingController c = filled();
        Test.startTest();
        c.submit();
        Test.stopTest();                       // the platform event is delivered here
        System.assert(c.success, c.message);
        System.assert(c.message.contains('TS09AB1234'), 'registration is cleaned up: ' + c.message);
        Booking__c b = [SELECT Source__c, Status__c, Vehicle__r.Registration_No__c FROM Booking__c];
        System.assertEquals('Public page', b.Source__c);
        System.assertEquals('Requested', b.Status__c);
        System.assertEquals('TS09AB1234', b.Vehicle__r.Registration_No__c);
    }

    @IsTest
    static void slotIsStoredInIndiaTime() {
        PublicBookingController c = filled();
        c.slotHour = '10';
        Test.startTest();
        c.submit();
        Test.stopTest();
        Datetime stored = [SELECT Booking_Date_and_Time__c FROM Booking__c].Booking_Date_and_Time__c;
        System.assertEquals('10:00', stored.format('HH:mm', 'Asia/Kolkata'));
    }

    @IsTest
    static void honeypotPublishesNothing() {
        PublicBookingController c = filled();
        c.website = 'http://spam.example';
        Test.startTest();
        c.submit();
        Test.stopTest();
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
        Test.getEventBus().deliver();
        System.assertEquals(0, [SELECT COUNT() FROM Booking__c]);
    }

    @IsTest
    static void takenSlotIsRejectedOnThePage() {
        existingBookingAtTheSameSlot('Phone');
        PublicBookingController c = filled();
        c.submit();
        System.assert(!c.success);
        System.assert(c.message.contains('already booked'), c.message);
    }

    @IsTest
    static void dailyCapIsEnforcedOnThePage() {
        existingBookingAtTheSameSlot('Public page');
        PublicBookingController.dailyCap = 1;
        PublicBookingController c = filled();
        c.slotHour = '15';
        c.submit();
        System.assert(!c.success);
        System.assert(c.message.contains('limit'), c.message);
    }

    @IsTest
    static void dropDownListsAreFilled() {
        PublicBookingController c = new PublicBookingController();
        System.assertEquals(2, c.getBranchOptions().size(), 'placeholder plus one branch');
        System.assertEquals(7, c.getDateOptions().size());
        System.assertEquals(9, c.getHourOptions().size());
    }
}
