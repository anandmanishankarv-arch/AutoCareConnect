@IsTest
private class VehicleStatusAgentActionTest {

    @TestSetup
    static void setup() {
        Contact owner = new Contact(LastName = 'Kumar', Phone = '98765-00001');
        insert owner;
        Branch__c branch = new Branch__c(Name = 'Test Branch', City__c = 'Hyderabad');
        insert branch;
        Vehicle__c withJob = new Vehicle__c(Registration_No__c = 'TS09AB1234', customer__c = owner.Id, Agent_Lookup_Allowed__c = true);
        Vehicle__c withBooking = new Vehicle__c(Registration_No__c = 'TS09AB5678', customer__c = owner.Id, Agent_Lookup_Allowed__c = true);
        Vehicle__c empty = new Vehicle__c(Registration_No__c = 'TS09AB9999', customer__c = owner.Id, Agent_Lookup_Allowed__c = true);
        Vehicle__c notAllowed = new Vehicle__c(Registration_No__c = 'TS09AB0000', customer__c = owner.Id);
        insert new List<Vehicle__c>{ withJob, withBooking, empty, notAllowed };
        insert new Service_Job__c(Vehicle__c = withJob.Id, Branch__c = branch.Id, Branch_Location__c = 'Hyderabad');
        insert new Booking__c(Vehicle__c = withBooking.Id, Branch__c = branch.Id, Status__c = 'Requested',
            Booking_Date_and_Time__c = Datetime.newInstanceGmt(Date.today().addDays(3), Time.newInstance(5, 30, 0, 0)));
    }

    private static VehicleStatusAgentAction.Result ask(String reg, String phone) {
        VehicleStatusAgentAction.Request r = new VehicleStatusAgentAction.Request();
        r.registrationNo = reg;
        r.phoneLast4 = phone;
        return VehicleStatusAgentAction.getStatus(new List<VehicleStatusAgentAction.Request>{ r })[0];
    }

    private static void setStatus(String status) {
        update new Service_Job__c(Id = [SELECT Id FROM Service_Job__c LIMIT 1].Id, Status__c = status);
    }

    @IsTest
    static void bookedJobIsNotStartedYet() {
        VehicleStatusAgentAction.Result res = ask('TS09AB1234', '0001');
        System.assert(res.verified);
        System.assert(res.answer.contains('is booked at Test Branch'), res.answer);
    }

    @IsTest
    static void readyJobSaysReadyForPickup() {
        setStatus('In Progress');
        setStatus('Ready');
        VehicleStatusAgentAction.Result res = ask('ts09 ab 1234', '0001');   // spaces and lower case are tolerated
        System.assert(res.verified);
        System.assert(res.answer.contains('is ready for pickup at Test Branch'), res.answer);
    }

    @IsTest
    static void inProgressJobSaysNotReady() {
        setStatus('In Progress');
        System.assert(ask('TS09AB1234', '0001').answer.contains('not ready yet'));
    }

    @IsTest
    static void wrongPhoneDigitsGetTheGenericMessage() {
        VehicleStatusAgentAction.Result res = ask('TS09AB1234', '9999');
        System.assert(!res.verified);
        System.assertEquals(VehicleStatusAgentAction.NOT_FOUND, res.answer);
    }

    @IsTest
    static void unknownRegistrationGetsTheSameGenericMessage() {
        VehicleStatusAgentAction.Result res = ask('XX00ZZ0000', '0001');
        System.assert(!res.verified);
        System.assertEquals(VehicleStatusAgentAction.NOT_FOUND, res.answer);
    }

    @IsTest
    static void vehicleNotAllowedForAgentLookupLooksLikeNotFound() {
        VehicleStatusAgentAction.Result res = ask('TS09AB0000', '0001');   // right digits, but not a demo vehicle
        System.assert(!res.verified);
        System.assertEquals(VehicleStatusAgentAction.NOT_FOUND, res.answer);
    }

    @IsTest
    static void badPhoneInputIsRejected() {
        System.assert(!ask('TS09AB1234', '12').verified, 'too short');
        System.assert(!ask('TS09AB1234', null).verified, 'missing');
        System.assert(!ask(null, '0001').verified, 'no registration');
    }

    @IsTest
    static void vehicleWithOnlyABookingMentionsTheBooking() {
        VehicleStatusAgentAction.Result res = ask('TS09AB5678', '0001');
        System.assert(res.verified);
        System.assert(res.answer.contains('no service job yet') && res.answer.contains('booked at Test Branch'), res.answer);
        System.assert(res.answer.contains('11:00'), 'India time is shown: ' + res.answer);
    }

    @IsTest
    static void vehicleWithNothingIsExplained() {
        VehicleStatusAgentAction.Result res = ask('TS09AB9999', '0001');
        System.assert(res.verified);
        System.assert(res.answer.contains('no service jobs or bookings'), res.answer);
    }

    @IsTest
    static void repeatedWrongTriesAreStoppedEvenWithTheRightDigits() {
        VehicleStatusAgentAction.maxFailsPerVehicle = 2;
        ask('TS09AB1234', '1111');
        ask('TS09AB1234', '2222');
        VehicleStatusAgentAction.Result res = ask('TS09AB1234', '0001');       // the right digits, but too late
        System.assert(!res.verified);
        System.assertEquals(VehicleStatusAgentAction.TOO_MANY, res.answer);
        System.assert(ask('TS09AB5678', '0001').verified, 'another vehicle is not affected');
    }

    @IsTest
    static void tooManyWrongTriesOverallStopsEveryone() {
        VehicleStatusAgentAction.maxFailsPerHour = 2;
        ask('XX00ZZ0001', '1111');
        ask('XX00ZZ0002', '1111');
        System.assertEquals(VehicleStatusAgentAction.TOO_MANY, ask('TS09AB1234', '0001').answer);
    }

    @IsTest
    static void manyQuestionsInOneCallUseFewQueries() {
        List<VehicleStatusAgentAction.Request> reqs = new List<VehicleStatusAgentAction.Request>();
        for (Integer i = 0; i < 5; i++) {
            VehicleStatusAgentAction.Request r = new VehicleStatusAgentAction.Request();
            r.registrationNo = 'TS09AB1234';
            r.phoneLast4 = '0001';
            reqs.add(r);
        }
        List<VehicleStatusAgentAction.Result> out = VehicleStatusAgentAction.getStatus(reqs);
        System.assertEquals(5, out.size());
        System.assert(Limits.getQueries() <= 6, 'Queries used: ' + Limits.getQueries());
    }
}
