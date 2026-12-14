public with sharing class BookingSlotController {

    private static final Integer FIRST_HOUR = 9;
    private static final Integer LAST_HOUR = 17;

    public class Slot {
        @AuraEnabled public Integer hour;
        @AuraEnabled public String label;
        @AuraEnabled public Boolean taken;

        public Slot(Integer hour, Boolean taken) {
            this.hour = hour;
            this.label = String.valueOf(hour).leftPad(2, '0') + ':00';
            this.taken = taken;
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<Branch__c> getBranches() {
        return [
            SELECT Id, Name
            FROM Branch__c
            WITH USER_MODE
            ORDER BY Name
            LIMIT 200
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Slot> getSlots(Id branchId, Date slotDate) {
        if (branchId == null || slotDate == null) {
            throw error('Select a branch and a date.');
        }
        if (slotDate < Date.today()) {
            throw error('Select today or a future date.');
        }

        Datetime dayStart = Datetime.newInstance(slotDate, Time.newInstance(0, 0, 0, 0));
        Datetime dayEnd = dayStart.addDays(1);

        Set<Integer> takenHours = new Set<Integer>();
        for (Booking__c b : [
            SELECT Booking_Date_and_Time__c
            FROM Booking__c
            WHERE Branch__c = :branchId
            AND Status__c != 'Cancelled'
            AND Booking_Date_and_Time__c >= :dayStart
            AND Booking_Date_and_Time__c < :dayEnd
            WITH USER_MODE
        ]) {
            takenHours.add(b.Booking_Date_and_Time__c.hour());
        }

        List<Slot> slots = new List<Slot>();
        for (Integer h = FIRST_HOUR; h <= LAST_HOUR; h++) {
            slots.add(new Slot(h, takenHours.contains(h)));
        }
        return slots;
    }

    private static AuraHandledException error(String message) {
        AuraHandledException e = new AuraHandledException(message);
        e.setMessage(message);
        return e;
    }
}
