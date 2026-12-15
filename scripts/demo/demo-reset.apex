// DEMO RESET: removes records created by the demo users and by the public booking page.
// It never touches records created by anyone else (sample customers, your own admin work).
//
// How to use:
//   1. Run it as it is. It only COUNTS what it would delete (doDelete = false).
//   2. If the numbers look right, change doDelete to true and run it again.
//
//   sf apex run -f scripts/demo/demo-reset.apex -o autocare
Boolean doDelete = false;

Set<Id> actors = new Set<Id>();
for (User u : [SELECT Id FROM User WHERE Username LIKE 'demo.%@autocare.demo' OR Username LIKE 'book_autocare@%']) {
    actors.add(u.Id);
}

List<Booking__c> bookings = [SELECT Id FROM Booking__c WHERE CreatedById IN :actors OR Source__c = 'Public page'];
List<Service_Job__c> jobs = [SELECT Id FROM Service_Job__c WHERE CreatedById IN :actors];
Set<Id> jobIds = new Map<Id, Service_Job__c>(jobs).keySet();
List<Invoice__c> invoices = [SELECT Id FROM Invoice__c WHERE Service_Job__c IN :jobIds];
List<Task> tasks = [SELECT Id FROM Task WHERE WhatId IN :jobIds];
Set<Id> publicVehicleIds = new Set<Id>();
for (Booking__c b : [SELECT Vehicle__c FROM Booking__c WHERE Source__c = 'Public page']) { publicVehicleIds.add(b.Vehicle__c); }
List<Vehicle__c> vehicles = [SELECT Id FROM Vehicle__c WHERE CreatedById IN :actors OR Id IN :publicVehicleIds];
Set<Id> publicContactIds = new Set<Id>();
for (Vehicle__c v : [SELECT customer__c FROM Vehicle__c WHERE Id IN :publicVehicleIds]) { publicContactIds.add(v.customer__c); }
List<Contact> contacts = [SELECT Id FROM Contact WHERE Id IN :publicContactIds OR (CreatedById IN :actors AND Email = null)];
List<Error_Log__c> logs = [SELECT Id FROM Error_Log__c WHERE CreatedById IN :actors];

System.debug('DEMO RESET (doDelete=' + doDelete + ')'
    + ' bookings=' + bookings.size() + ' jobs=' + jobs.size() + ' invoices=' + invoices.size()
    + ' tasks=' + tasks.size() + ' vehicles=' + vehicles.size() + ' contacts=' + contacts.size()
    + ' errorLogs=' + logs.size());

if (doDelete) {
    // Order matters: children first
    delete tasks;
    delete invoices;
    delete jobs;          // line items go with their job
    delete bookings;
    delete vehicles;
    delete contacts;
    delete logs;
    System.debug('DEMO RESET: done');
}
