trigger ServiceJobTrigger on Service_Job__c (after update) {
    ServiceJobTriggerHandler.afterUpdate(Trigger.new, Trigger.oldMap);
}