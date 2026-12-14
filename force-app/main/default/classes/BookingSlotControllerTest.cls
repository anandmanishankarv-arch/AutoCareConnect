@isTest
private class BookingSlotControllerTest {

    private static Branch__c newBranch(String name) {
        Branch__c b = new Branch__c(Name = name, City__c = 'Hyderabad');
        insert b;
        return b;
    }

    private static Vehicle__c newVehicle() {
        Vehicle__c v = new Vehicle__c(Registration_No__c = 'TS09AB1234');
        insert v;
        return v;
    }

    private static Booking__c booking(Id branchId, Id vehicleId, Date d, Integer hour, String status) {
        return new Booking__c(
            Branch__c = branchId,
            Vehicle__c = vehicleId,
            Status__c = status,
            Booking_Date_and_Time__c = Datetime.newInstance(d, Time.newInstance(hour, 0, 0, 0))
        );
    }

    private static BookingSlotController.Slot slotAt(List<BookingSlotController.Slot> slots, Integer hour) {
        for (BookingSlotController.Slot s : slots) {
            if (s.hour == hour) {
                return s;
            }
        }
        return null;
    }

    @isTest static void marksBookedSlotsAndIgnoresCancelled() {
        Branch__c b = newBranch('Branch A');
        Vehicle__c v = newVehicle();
        Date d = Date.today().addDays(1);
        insert new List<Booking__c>{
            booking(b.Id, v.Id, d, 10, 'Confirmed'),
            booking(b.Id, v.Id, d, 11, 'Cancelled')
        };

        Test.startTest();
        List<BookingSlotController.Slot> slots = BookingSlotController.getSlots(b.Id, d);
        Test.stopTest();

        System.assertEquals(9, slots.size(), 'Slots run 09:00 to 17:00');
        System.assertEquals('09:00', slots[0].label);
        System.assertEquals(true, slotAt(slots, 10).taken, '10:00 is booked');
        System.assertEquals(false, slotAt(slots, 11).taken, 'Cancelled booking frees the slot');
        System.assertEquals(false, slotAt(slots, 9).taken);
    }

    @isTest static void otherBranchAndOtherDayDoNotBlockSlots() {
        Branch__c a = newBranch('Branch A');
        Branch__c other = newBranch('Branch B');
        Vehicle__c v = newVehicle();
        Date d = Date.today().addDays(1);
        insert new List<Booking__c>{
            booking(other.Id, v.Id, d, 9, 'Requested'),
            booking(a.Id, v.Id, d.addDays(1), 9, 'Requested')
        };

        for (BookingSlotController.Slot s : BookingSlotController.getSlots(a.Id, d)) {
            System.assertEquals(false, s.taken, 'No slot should be taken at ' + s.label);
        }
    }

    @isTest static void bulkBookingsFillEverySlot() {
        Branch__c b = newBranch('Branch A');
        Vehicle__c v = newVehicle();
        Date d = Date.today().addDays(2);
        List<Booking__c> all = new List<Booking__c>();
        for (Integer h = 9; h <= 17; h++) {
            all.add(booking(b.Id, v.Id, d, h, 'Confirmed'));
        }
        insert all;

        for (BookingSlotController.Slot s : BookingSlotController.getSlots(b.Id, d)) {
            System.assertEquals(true, s.taken, 'Every slot is booked at ' + s.label);
        }
    }

    @isTest static void pastDateThrowsFriendlyError() {
        Branch__c b = newBranch('Branch A');
        try {
            BookingSlotController.getSlots(b.Id, Date.today().addDays(-1));
            System.assert(false, 'Expected an exception');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('future date'), e.getMessage());
        }
    }

    @isTest static void missingInputsThrowFriendlyError() {
        try {
            BookingSlotController.getSlots(null, Date.today());
            System.assert(false, 'Expected an exception');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('Select a branch'), e.getMessage());
        }
    }

    @isTest static void branchesAreReturnedByName() {
        newBranch('Zeta');
        newBranch('Alpha');
        List<Branch__c> branches = BookingSlotController.getBranches();
        System.assert(branches.size() >= 2);
        for (Integer i = 1; i < branches.size(); i++) {
            System.assert(branches[i - 1].Name <= branches[i].Name, 'Sorted by name');
        }
    }
}
