@IsTest
private class SecureJobServiceTest {

    private static User makeUser(Id profileId, String alias) {
        return new User(
            Alias = alias, Email = alias + '@example.com', EmailEncodingKey = 'UTF-8',
            LastName = alias, LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US',
            ProfileId = profileId, TimeZoneSidKey = 'Asia/Kolkata',
            Username = alias + System.currentTimeMillis() + '@autocare-test.example.com');
    }

    @TestSetup
    static void setup() {
        Profile standard = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User alice = makeUser(standard.Id, 'alice18');   // owns the job, has object access
        User bob = makeUser(standard.Id, 'bob18');       // has object access, does not own the job
        User carol = makeUser(standard.Id, 'carol18');   // has no object access at all
        insert new List<User>{ alice, bob, carol };

        PermissionSet ps = new PermissionSet(Name = 'AC18_Job_Access', Label = 'AC18 Job Access');
        insert ps;
        insert new ObjectPermissions(ParentId = ps.Id, SobjectType = 'Service_Job__c',
            PermissionsRead = true, PermissionsEdit = true);
        insert new List<PermissionSetAssignment>{
            new PermissionSetAssignment(AssigneeId = alice.Id, PermissionSetId = ps.Id),
            new PermissionSetAssignment(AssigneeId = bob.Id, PermissionSetId = ps.Id)
        };

        // In this org every profile can read and edit the Estimate field. For this test only
        // (everything is rolled back afterwards) we remove that access from the Standard User profile.
        delete [
            SELECT Id FROM FieldPermissions
            WHERE SobjectType = 'Service_Job__c' AND Field = 'Service_Job__c.Estimate_Amount__c'
            AND Parent.Profile.Name = 'Standard User'
        ];

        // Setup objects and normal records cannot be mixed in one transaction, so run as the current user
        System.runAs(new User(Id = UserInfo.getUserId())) {
            Branch__c branch = new Branch__c(Name = 'Test Branch', City__c = 'Hyderabad');
            insert branch;
            Vehicle__c vehicle = new Vehicle__c(Registration_No__c = 'TS09AB1234');
            insert vehicle;
            // Owned by Alice. Service Job is Private, so Bob cannot see it.
            insert new Service_Job__c(Vehicle__c = vehicle.Id, Branch__c = branch.Id,
                Branch_Location__c = 'Hyderabad', Estimate_Amount__c = 5000, OwnerId = alice.Id);
        }
    }

    private static User user(String alias) {
        return [SELECT Id FROM User WHERE Alias = :alias];
    }

    @IsTest
    static void sharingOwnerSeesTheJob() {
        System.runAs(user('alice18')) {
            System.assertEquals(1, SecureJobService.getVisibleJobs().size());
        }
    }

    @IsTest
    static void sharingAnotherUserDoesNotSeeTheJob() {
        System.runAs(user('bob18')) {
            System.assertEquals(0, SecureJobService.getVisibleJobs().size());
        }
    }

    @IsTest
    static void crudUserWithoutObjectAccessIsRejected() {
        System.runAs(user('carol18')) {
            try {
                SecureJobService.getJobsStrict();
                System.assert(false, 'Should have thrown');
            } catch (QueryException e) {
                System.assert(true);
            }
        }
    }

    @IsTest
    static void flsStrictUpdateIsBlockedForAProtectedField() {
        Service_Job__c job = [SELECT Id FROM Service_Job__c LIMIT 1];
        Boolean blocked = false;
        System.runAs(user('alice18')) {
            try {
                SecureJobService.updateEstimate(job.Id, 9999);
            } catch (Exception e) {
                blocked = true;
            }
        }
        System.assert(blocked, 'The update should have been blocked');
    }

    @IsTest
    static void flsForgivingSaveDropsOnlyTheProtectedField() {
        Service_Job__c job = [SELECT Id FROM Service_Job__c LIMIT 1];
        Set<String> removed;
        System.runAs(user('alice18')) {
            removed = SecureJobService.saveJobIgnoringProtectedFields(
                new Service_Job__c(Id = job.Id, Estimate_Amount__c = 9999, Due_Date__c = Date.today().addDays(3)));
        }
        System.assert(removed.contains('Estimate_Amount__c'), 'Estimate was ignored');
        Service_Job__c after = [SELECT Estimate_Amount__c, Due_Date__c FROM Service_Job__c WHERE Id = :job.Id];
        System.assertEquals(5000, after.Estimate_Amount__c, 'Protected field unchanged');
        System.assertEquals(Date.today().addDays(3), after.Due_Date__c, 'Allowed field saved');
    }

    @IsTest
    static void adminWithFullAccessUsesStrictQuery() {
        System.assertEquals(1, SecureJobService.getJobsStrict().size());
    }
}