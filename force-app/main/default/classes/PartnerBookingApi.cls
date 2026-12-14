@RestResource(urlMapping='/autocare/v1/bookings/*')
global with sharing class PartnerBookingApi {

    // The JSON the partner sends. Field names must match the JSON keys.
    public class BookingRequest {
        public String registrationNo;
        public String branchName;
        public Datetime slot;
    }

    @HttpPost
    global static void createBooking() {
        RestResponse res = RestContext.response;
        res.addHeader('Content-Type', 'application/json');

        // 1. Read and parse the body
        BookingRequest body;
        try {
            body = (BookingRequest) JSON.deserialize(
                RestContext.request.requestBody.toString(), BookingRequest.class);
        } catch (Exception e) {
            fail(res, 400, 'Request body must be valid JSON with registrationNo, branchName and slot.');
            return;
        }

        // 2. Validate the input
        if (body == null || String.isBlank(body.registrationNo)
            || String.isBlank(body.branchName) || body.slot == null) {
            fail(res, 400, 'registrationNo, branchName and slot are all required.');
            return;
        }
        if (body.slot < Datetime.now()) {
            fail(res, 400, 'slot must be in the future.');
            return;
        }

        // 3. Find the vehicle and the branch
        List<Vehicle__c> vehicles = [
            SELECT Id FROM Vehicle__c
            WHERE Registration_No__c = :body.registrationNo.trim()
            WITH USER_MODE LIMIT 1
        ];
        if (vehicles.isEmpty()) {
            fail(res, 404, 'No vehicle found with registration ' + body.registrationNo + '.');
            return;
        }
        List<Branch__c> branches = [
            SELECT Id FROM Branch__c
            WHERE Name = :body.branchName.trim()
            WITH USER_MODE LIMIT 1
        ];
        if (branches.isEmpty()) {
            fail(res, 404, 'No branch found named ' + body.branchName + '.');
            return;
        }

        // 4. Is the slot already taken at that branch?
        Id branchId = branches[0].Id;
        Datetime slotEnd = body.slot.addHours(1);
        List<Booking__c> clash = [
            SELECT Id FROM Booking__c
            WHERE Branch__c = :branchId
            AND Status__c != 'Cancelled'
            AND Booking_Date_and_Time__c >= :body.slot
            AND Booking_Date_and_Time__c < :slotEnd
            WITH USER_MODE LIMIT 1
        ];
        if (!clash.isEmpty()) {
            fail(res, 409, 'That slot is already booked at this branch.');
            return;
        }

        // 5. Create the booking
        Booking__c booking = new Booking__c(
            Vehicle__c = vehicles[0].Id,
            Branch__c = branchId,
            Booking_Date_and_Time__c = body.slot,
            Status__c = 'Requested'
        );
        try {
            insert as user booking;
        } catch (DmlException e) {
            fail(res, 400, e.getDmlMessage(0));
            return;
        }

        Booking__c saved = [SELECT Name FROM Booking__c WHERE Id = :booking.Id];
        res.statusCode = 201;
        res.responseBody = Blob.valueOf(JSON.serialize(new Map<String, String>{
            'bookingId' => booking.Id,
            'name' => saved.Name,
            'status' => 'Requested'
        }));
    }

    private static void fail(RestResponse res, Integer statusCode, String message) {
        res.statusCode = statusCode;
        res.responseBody = Blob.valueOf(JSON.serialize(new Map<String, String>{ 'error' => message }));
    }
}