public with sharing class SecureJobService {

    // STRICT: WITH USER_MODE enforces sharing, object access and field-level security together.
    // If the user cannot access the object or a field in the query, a QueryException is thrown.
    public static List<Service_Job__c> getJobsStrict() {
        return [
            SELECT Id, Name, Status__c
            FROM Service_Job__c
            WITH USER_MODE
            ORDER BY Name
            LIMIT 50
        ];
    }

    // SHARING ONLY: a plain query inside a "with sharing" class returns only the records the
    // user is allowed to see (owner, role hierarchy, sharing rules), but does not check CRUD or FLS.
    public static List<Service_Job__c> getVisibleJobs() {
        return [SELECT Id, Name, Status__c FROM Service_Job__c ORDER BY Name LIMIT 50];
    }

    // FORGIVING FLS: remove the fields the user may not edit, then save what is left.
    // The removed field names are returned so the caller can tell the user what was ignored.
    public static Set<String> saveJobIgnoringProtectedFields(Service_Job__c job) {
        SObjectAccessDecision decision = Security.stripInaccessible(AccessType.UPDATABLE, new List<Service_Job__c>{ job });
        update as user decision.getRecords();
        return decision.getRemovedFields().get('Service_Job__c') == null
            ? new Set<String>()
            : decision.getRemovedFields().get('Service_Job__c');
    }

    // STRICT FLS: "as user" fails the whole save if any field is not editable by the caller.
    public static void updateEstimate(Id jobId, Decimal amount) {
        update as user new Service_Job__c(Id = jobId, Estimate_Amount__c = amount);
    }
}