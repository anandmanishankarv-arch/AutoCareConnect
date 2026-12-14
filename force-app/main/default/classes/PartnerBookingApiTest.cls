@IsTest
private class PartnerBookingApiTest {

    @TestSetup
    static void setup() {
        insert new Branch__c(Name = 'Test Branch', City__c = 'Hyderabad');
        insert new Vehicle__c(Registration_No__c = 'TS09AB1234');
    }

    // Builds the fake request, calls the API, and returns the response
    private static RestResponse post(String jsonBody) {
        RestRequest req = new RestRequest();
        req.requestUri = '/services/apexrest/autocare/v1/bookings';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(jsonBody);
        RestContext.request = req;
        RestContext.response = new RestResponse();
        PartnerBookingApi.createBooking();
        return RestContext.response;
    }

    private static String body(String reg, String branch, Datetime slot) {
        return JSON.serialize(new Map<String, Object>{
            'registrationNo' => reg, 'branchName' => branch, 'slot' => slot });
    }

    @IsTest
    static void createsBooking() {
        RestResponse res = post(body('TS09AB1234', 'Test Branch', Datetime.now().addDays(2)));
        System.assertEquals(201, res.statusCode);
        System.assertEquals(1, [SELECT COUNT() FROM Booking__c]);
        System.assert(res.responseBody.toString().contains('Requested'));
    }

    @IsTest
    static void rejectsInvalidJson() {
        System.assertEquals(400, post('not json').statusCode);
    }

    @IsTest
    static void rejectsMissingField() {
        System.assertEquals(400, post('{"registrationNo":"TS09AB1234"}').statusCode);
    }

    @IsTest
    static void rejectsPastSlot() {
        System.assertEquals(400,
            post(body('TS09AB1234', 'Test Branch', Datetime.now().addDays(-1))).statusCode);
    }

    @IsTest
    static void unknownVehicleIs404() {
        System.assertEquals(404,
            post(body('KA01ZZ9999', 'Test Branch', Datetime.now().addDays(2))).statusCode);
    }

    @IsTest
    static void unknownBranchIs404() {
        System.assertEquals(404,
            post(body('TS09AB1234', 'Nowhere', Datetime.now().addDays(2))).statusCode);
    }

    @IsTest
    static void takenSlotIs409() {
        Datetime slot = Datetime.now().addDays(2);
        System.assertEquals(201, post(body('TS09AB1234', 'Test Branch', slot)).statusCode);
        System.assertEquals(409, post(body('TS09AB1234', 'Test Branch', slot)).statusCode);
    }
}