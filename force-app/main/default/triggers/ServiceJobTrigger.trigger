trigger ServiceJobTrigger on Service_Job__c (before update, after update) {
    if (Trigger.isBefore) {
        ServiceJobTriggerHandler.beforeUpdate(Trigger.new, Trigger.oldMap);
    } else {
        ServiceJobTriggerHandler.afterUpdate(Trigger.new, Trigger.oldMap);
    }
}
