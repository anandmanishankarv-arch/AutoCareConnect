trigger PublicBookingTrigger on Public_Booking__e (after insert) {
    PublicBookingProcessor.process(Trigger.new);
}
