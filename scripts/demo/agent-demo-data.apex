// Agent demo data: lets the public AutoCare Assistant talk about two demo cars.
// Run once:  sf apex run -f scripts/demo/agent-demo-data.apex -o autocare
// TS09ZZ0001 (phone digits 0001): job Ready.   TS09ZZ0002 (phone digits 0002): job In Progress.
List<Vehicle__c> demo = [SELECT Id, Registration_No__c FROM Vehicle__c WHERE Registration_No__c IN ('TS09ZZ0001','TS09ZZ0002')];
for (Vehicle__c v : demo) { v.Agent_Lookup_Allowed__c = true; }
update demo;
Branch__c hyd = [SELECT Id FROM Branch__c WHERE Name = 'Hyderabad Central' LIMIT 1];
Map<String, Id> byReg = new Map<String, Id>();
for (Vehicle__c v : demo) byReg.put(v.Registration_No__c, v.Id);
Integer existing = [SELECT COUNT() FROM Service_Job__c WHERE Vehicle__c IN :byReg.values()];
if (existing == 0) {
    Service_Job__c ready = new Service_Job__c(Vehicle__c = byReg.get('TS09ZZ0001'), Branch__c = hyd.Id, Branch_Location__c = 'Hyderabad');
    Service_Job__c busy = new Service_Job__c(Vehicle__c = byReg.get('TS09ZZ0002'), Branch__c = hyd.Id, Branch_Location__c = 'Hyderabad');
    insert new List<Service_Job__c>{ ready, busy };      // a flow forces new jobs to Booked
    ready.Status__c = 'In Progress'; busy.Status__c = 'In Progress';
    update new List<Service_Job__c>{ ready, busy };
    ready.Status__c = 'Ready';
    update ready;
}
for (Service_Job__c j : [SELECT Name, Status__c, Vehicle__r.Registration_No__c FROM Service_Job__c WHERE Vehicle__c IN :byReg.values()]) {
    System.debug('DEMOJOB ' + j.Name + ' ' + j.Vehicle__r.Registration_No__c + ' ' + j.Status__c);
}
