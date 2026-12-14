import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';

export default class NewBookingForm extends NavigationMixin(LightningElement) {
    errorMessage;

    handleSubmit(event) {
        event.preventDefault();
        const fields = event.detail.fields;
        const when = fields.Booking_Date_and_Time__c;

        if (when && new Date(when) < new Date()) {
            this.errorMessage = 'Booking date and time cannot be in the past.';
            return;
        }

        this.errorMessage = undefined;
        this.template.querySelector('lightning-record-edit-form').submit(fields);
    }

    handleSuccess(event) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Booking created',
                message: 'The booking was saved.',
                variant: 'success'
            })
        );
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: event.detail.id,
                objectApiName: 'Booking__c',
                actionName: 'view'
            }
        });
    }

    handleError(event) {
        const detail = event.detail;
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Could not save the booking',
                message: (detail && (detail.detail || detail.message)) || 'Unknown error',
                variant: 'error'
            })
        );
    }

    handleCancel() {
        this.errorMessage = undefined;
        this.template.querySelectorAll('lightning-input-field').forEach((field) => field.reset());
    }
}