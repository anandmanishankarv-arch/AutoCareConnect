@IsTest
private class PublicBookingProcessorTest {

    @TestSetup
    static void setup() {
        insert new Branch__c(Name = 'Test Branch', City__c = 'Hyderabad');
    }

    private static Public_Booking__e event(String reg, Integer hour) {
        return new Public_Booking__e(
            Visitor_Name__c = 'Asha Kumar', Phone__c = '9876543210', Registration_No__c = reg,
            Branch_Id__c = String.valueOf([SELECT Id FROM Branch__c LIMIT 1].Id),
            Slot__c = Datetime.newInstanceGmt(Date.today().addDays(3), Time.newInstance(hour, 0, 0, 0)));
    }

    private static void publish(List<Public_Booking__e> events) {
        Test.startTest();
        EventBus.publish(events);
        Test.stopTest();      // delivers the events to the trigger
    }

    @IsTest
    static void eventCreatesContactVehicleAndBooking() {
        publish(new List<Public_Booking__e>{ event('TS09AB1234', 5) });
        Booking__c b = [SELECT Source__c, Status__c, Vehicle__r.Registration_No__c, Vehicle__r.customer__r.LastName,
                               Vehicle__r.customer__r.Email, Customer__r.LastName FROM Booking__c];
        System.assertEquals('Public page', b.Source__c);
        System.assertEquals('Requested', b.Status__c);
        System.assertEquals('TS09AB1234', b.Vehicle__r.Registration_No__c);
        System.assertEquals('Kumar', b.Vehicle__r.customer__r.LastName);
        System.assertEquals(null, b.Vehicle__r.customer__r.Email, 'no email is ever stored');
        System.assertEquals('Kumar', b.Customer__r.LastName, 'the customer flow still runs');
        System.assert([SELECT Agent_Lookup_Allowed__c FROM Vehicle__c LIMIT 1].Agent_Lookup_Allowed__c, 'public-page vehicles may be looked up by the agent');
    }

    @IsTest
    static void manyEventsAreProcessedTogether() {
        publish(new List<Public_Booking__e>{ event('TS09AB1111', 5), event('TS09AB2222', 7), event('TS09AB3333', 9) });
        System.assertEquals(3, [SELECT COUNT() FROM Booking__c]);
        System.assertEquals(3, [SELECT COUNT() FROM Vehicle__c]);
    }

    @IsTest
    static void sameSlotInOneBatchGivesOnlyOneBooking() {
        publish(new List<Public_Booking__e>{ event('TS09AB1111', 5), event('TS09AB2222', 5) });
        System.assertEquals(1, [SELECT COUNT() FROM Booking__c]);
        System.assertEquals(1, [SELECT COUNT() FROM Error_Log__c WHERE Flow_Name__c = 'PublicBookingProcessor']);
    }

    @IsTest
    static void existingRegistrationIsRejectedAndLogged() {
        insert new Vehicle__c(Registration_No__c = 'TS09AB1234');
        publish(new List<Public_Booking__e>{ event('TS09AB1234', 5) });
        System.assertEquals(0, [SELECT COUNT() FROM Booking__c]);
        System.assertEquals(1, [SELECT COUNT() FROM Error_Log__c WHERE Flow_Name__c = 'PublicBookingProcessor']);
    }

    @IsTest
    static void unknownBranchIsRejected() {
        Public_Booking__e e = event('TS09AB1234', 5);
        e.Branch_Id__c = 'not-an-id';
        publish(new List<Public_Booking__e>{ e });
        System.assertEquals(0, [SELECT COUNT() FROM Booking__c]);
        System.assertEquals(1, [SELECT COUNT() FROM Error_Log__c]);
    }

    @IsTest
    static void dailyCapIsEnforcedByTheProcessor() {
        PublicBookingProcessor.dailyCap = 1;
        publish(new List<Public_Booking__e>{ event('TS09AB1111', 5), event('TS09AB2222', 7) });
        System.assertEquals(1, [SELECT COUNT() FROM Booking__c]);
    }
}
