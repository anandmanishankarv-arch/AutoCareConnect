trigger VehicleReadyTrigger on Vehicle_Ready__e (after insert) {
    VehicleReadyNotifier.createNotifications(Trigger.new);
}
