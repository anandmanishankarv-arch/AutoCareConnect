// Subscriber logic for the Vehicle Ready platform event.
// Event triggers run as the Automated Process user, who is not a normal user and may not
// own or see the records, so this class is "without sharing" on purpose and only does a
// narrow job: log a "customer notified" Task. It never exposes data to anyone.
public without sharing class VehicleReadyNotifier {

    public static void createNotifications(List<Vehicle_Ready__e> events) {
        Set<Id> jobIds = new Set<Id>();
        for (Vehicle_Ready__e evt : events) {
            if (String.isNotBlank(evt.Service_Job_Id__c)) {
                jobIds.add((Id) evt.Service_Job_Id__c);
            }
        }
        if (jobIds.isEmpty()) {
            return;
        }

        List<Task> tasks = new List<Task>();
        for (Service_Job__c job : [
            SELECT Id, Name, OwnerId, Branch__r.Name,
                   Vehicle__r.Registration_No__c, Vehicle__r.customer__c
            FROM Service_Job__c
            WHERE Id IN :jobIds
        ]) {
            if (job.Vehicle__r?.customer__c == null) {
                continue; // nobody to notify
            }
            tasks.add(new Task(
                Subject = 'Customer notified: vehicle ' + job.Vehicle__r.Registration_No__c + ' is ready',
                Description = 'Vehicle ' + job.Vehicle__r.Registration_No__c + ' (' + job.Name
                    + ') is ready for pickup at ' + job.Branch__r?.Name + '.',
                WhoId = job.Vehicle__r.customer__c,
                WhatId = job.Id,
                OwnerId = job.OwnerId,
                Status = 'Completed',
                Priority = 'Normal',
                ActivityDate = Date.today()
            ));
        }
        if (!tasks.isEmpty()) {
            insert tasks;
        }
    }
}
