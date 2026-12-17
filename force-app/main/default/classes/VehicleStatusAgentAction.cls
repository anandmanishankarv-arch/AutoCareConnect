// An action the AutoCare agent can call to answer "Is my car ready?".
// The agent passes the registration number and the last 4 digits of the customer's phone.
// We only answer when both match: that is the identity check, and we return ONLY a short sentence,
// never the record itself.
//
// Guardrails for a public agent:
//  1. Only vehicles with "Agent Lookup Allowed" ticked can be looked up (demo vehicles).
//  2. Rate limit: after a few wrong tries for the same registration, or too many wrong tries overall,
//     we stop answering for a while. Failures are written to Error_Log__c, which is also our counter.
//  3. The same message for "no such vehicle" and "wrong digits", so nobody learns which cars exist.
//
// Sharing: Service Jobs are Private and the agent runs as a special user that owns no records.
// We found that "without sharing" did not widen what the agent user sees in this org, so the agent user's permission set
// (AutoCare_Agent_Access) grants Read plus View All on Service Job and Contact, and this class stays "with sharing".
public with sharing class VehicleStatusAgentAction {

    public class Request {
        @InvocableVariable(label='Registration Number' description='The vehicle registration number, for example TS09AB1234' required=true)
        public String registrationNo;
        @InvocableVariable(label='Last 4 digits of phone' description='The last 4 digits of the phone number on the customer record. Used to confirm who is asking.' required=true)
        public String phoneLast4;
    }

    public class Result {
        @InvocableVariable(label='Answer' description='A plain-language answer to give to the customer')
        public String answer;
        @InvocableVariable(label='Verified' description='True only when the registration and phone digits matched')
        public Boolean verified;
    }

    @TestVisible private static final String NOT_FOUND =
        'I could not find a vehicle matching those details. Please check the registration number and the last 4 digits of the phone number on your account.';
    @TestVisible private static final String TOO_MANY =
        'There have been too many attempts. Please try again in a few minutes, or contact your service centre.';
    @TestVisible private static final String LOG_SOURCE = 'VehicleStatusAgent';
    @TestVisible private static Integer maxFailsPerVehicle = 5;     // per registration, per 15 minutes
    @TestVisible private static Integer maxFailsPerHour = 60;       // across all registrations

    @InvocableMethod(
        label='Get Vehicle Service Status'
        description='Looks up the latest service job (or booking) for a vehicle and says whether it is ready for pickup. Needs the registration number and the last 4 digits of the customer phone number.'
        category='AutoCare')
    public static List<Result> getStatus(List<Request> requests) {
        // 1. Clean the input and collect the registrations
        Set<String> regs = new Set<String>();
        for (Request r : requests) {
            if (r != null && r.registrationNo != null) {
                regs.add(clean(r.registrationNo));
            }
        }

        // 2. How many wrong tries recently? (two small queries for the whole batch)
        Datetime windowStart = Datetime.now().addMinutes(-15);
        Datetime hourStart = Datetime.now().addHours(-1);
        Set<String> regKeys = keys(regs);
        Map<String, Integer> failsByReg = new Map<String, Integer>();
        for (AggregateResult ar : [
            SELECT Record_Id__c reg, COUNT(Id) n FROM Error_Log__c
            WHERE Flow_Name__c = :LOG_SOURCE AND Record_Id__c IN :regKeys AND CreatedDate >= :windowStart
            GROUP BY Record_Id__c
        ]) {
            failsByReg.put((String) ar.get('reg'), (Integer) ar.get('n'));
        }
        Integer failsThisHour = [
            SELECT COUNT() FROM Error_Log__c
            WHERE Flow_Name__c = :LOG_SOURCE AND CreatedDate >= :hourStart
        ];

        // 3. Only demo vehicles that allow agent lookup
        Map<String, Vehicle__c> vehicleByReg = new Map<String, Vehicle__c>();
        for (Vehicle__c v : [
            SELECT Id, Registration_No__c, customer__r.Phone, customer__r.MobilePhone
            FROM Vehicle__c WHERE Registration_No__c IN :regs AND Agent_Lookup_Allowed__c = true
        ]) {
            vehicleByReg.put(clean(v.Registration_No__c), v);
        }

        // 4. Latest job and latest booking per vehicle (one query each)
        Map<Id, Service_Job__c> latestJob = new Map<Id, Service_Job__c>();
        for (Service_Job__c j : [
            SELECT Name, Status__c, Vehicle__c, Branch__r.Name
            FROM Service_Job__c WHERE Vehicle__c IN :vehicleByReg.values()
            ORDER BY CreatedDate DESC
        ]) {
            if (!latestJob.containsKey(j.Vehicle__c)) {
                latestJob.put(j.Vehicle__c, j);
            }
        }
        Map<Id, Booking__c> nextBooking = new Map<Id, Booking__c>();
        for (Booking__c b : [
            SELECT Vehicle__c, Status__c, Booking_Date_and_Time__c, Branch__r.Name
            FROM Booking__c WHERE Vehicle__c IN :vehicleByReg.values() AND Status__c != 'Cancelled'
            ORDER BY Booking_Date_and_Time__c DESC
        ]) {
            if (!nextBooking.containsKey(b.Vehicle__c)) {
                nextBooking.put(b.Vehicle__c, b);
            }
        }

        // 5. Build one answer per request; remember the wrong tries
        List<Result> results = new List<Result>();
        List<Error_Log__c> wrongTries = new List<Error_Log__c>();
        for (Request r : requests) {
            Result res = new Result();
            res.verified = false;
            String reg = (r == null || r.registrationNo == null) ? null : clean(r.registrationNo);
            String key = reg == null ? null : reg.left(18);

            if (failsThisHour >= maxFailsPerHour || (key != null && failsByReg.containsKey(key) && failsByReg.get(key) >= maxFailsPerVehicle)) {
                res.answer = TOO_MANY;
            } else {
                Vehicle__c v = reg == null ? null : vehicleByReg.get(reg);
                if (v != null && phoneMatches(v, r.phoneLast4)) {
                    res.verified = true;
                    res.answer = describe(v.Registration_No__c, latestJob.get(v.Id), nextBooking.get(v.Id));
                } else {
                    res.answer = NOT_FOUND;
                    wrongTries.add(ErrorLogger.build(LOG_SOURCE, key, 'Wrong or unknown details'));
                    failsThisHour++;
                    if (key != null) {
                        failsByReg.put(key, (failsByReg.containsKey(key) ? failsByReg.get(key) : 0) + 1);
                    }
                }
            }
            results.add(res);
        }
        ErrorLogger.save(wrongTries);
        return results;
    }

    private static Set<String> keys(Set<String> regs) {
        Set<String> out = new Set<String>();
        for (String r : regs) { out.add(r.left(18)); }
        return out;
    }

    private static String clean(String registration) {
        return registration.replaceAll('\\s', '').toUpperCase();
    }

    private static String digits(String value) {
        return value == null ? '' : value.replaceAll('[^0-9]', '');
    }

    private static Boolean phoneMatches(Vehicle__c v, String last4) {
        String given = digits(last4);
        if (given.length() != 4 || v.customer__r == null) {
            return false;
        }
        for (String phone : new List<String>{ digits(v.customer__r.Phone), digits(v.customer__r.MobilePhone) }) {
            if (phone.length() >= 4 && phone.endsWith(given)) {
                return true;
            }
        }
        return false;
    }

    // Turn a job status (or, with no job, a booking) into a friendly sentence
    private static String describe(String reg, Service_Job__c job, Booking__c booking) {
        if (job == null && booking != null) {
            String slotText = booking.Booking_Date_and_Time__c == null ? 'a date to be confirmed'
                : booking.Booking_Date_and_Time__c.format('EEE d MMM yyyy, HH:mm', 'Asia/Kolkata') + ' (India time)';
            String at = booking.Branch__r == null ? 'our service centre' : booking.Branch__r.Name;
            return 'I found vehicle ' + reg + '. It has no service job yet, but it is booked at ' + at + ' on ' + slotText
                + ' (booking status: ' + booking.Status__c + ').';
        }
        if (job == null) {
            return 'I found vehicle ' + reg + ', but it has no service jobs or bookings on record yet.';
        }
        String place = job.Branch__r == null ? 'our service centre' : job.Branch__r.Name;
        String prefix = 'Vehicle ' + reg + ' (job ' + job.Name + ') ';
        switch on job.Status__c {
            when 'Ready' { return 'Good news! ' + prefix + 'is ready for pickup at ' + place + '.'; }
            when 'In Progress' { return prefix + 'is being worked on at ' + place + '. It is not ready yet.'; }
            when 'Checked In' { return prefix + 'has arrived at ' + place + ' and will be started soon.'; }
            when 'Awaiting Approval' { return prefix + 'is waiting for the estimate to be approved at ' + place + '. Our advisor will contact you.'; }
            when 'Booked' { return prefix + 'is booked at ' + place + '. The work has not started yet.'; }
            when 'Delivered' { return prefix + 'has been completed and delivered from ' + place + '.'; }
            when 'Cancelled' { return prefix + 'was cancelled. Please contact ' + place + ' if you need a new booking.'; }
            when else { return prefix + 'is currently: ' + job.Status__c + '.'; }
        }
    }
}
