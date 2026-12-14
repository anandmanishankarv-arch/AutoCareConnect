import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import PART_PRICE from '@salesforce/schema/Part__c.Unit_Price__c';

export default class AddPartToJob extends LightningElement {
    @api recordId; // the Service Job the action was opened from
    errorMessage = '';
    partId;

    // re-runs every time partId changes; stays idle while partId is undefined
    @wire(getRecord, { recordId: '$partId', fields: [PART_PRICE] })
    part;

    get unitPrice() {
        return getFieldValue(this.part.data, PART_PRICE);
    }

    handlePartChange(event) {
        const value = event.detail.value;
        // lookups can send an array of Ids; empty when the part is cleared
        this.partId = Array.isArray(value) ? value[0] : value;
    }

    handleSubmit(event) {
        event.preventDefault(); // stop the default save so we can validate first
        const fields = { ...event.detail.fields };
        this.errorMessage = '';

        if (!fields.Part__c) {
            this.errorMessage = 'Select a part.';
            return;
        }
        if (!fields.Quantity__c || Number(fields.Quantity__c) < 1) {
            this.errorMessage = 'Quantity must be 1 or more.';
            return;
        }
        if (this.unitPrice === undefined || this.unitPrice === null) {
            this.errorMessage = 'This part has no unit price. Set one on the part first.';
            return;
        }
        fields.Service_Job__c = this.recordId; // attach the line to this job
        fields.Unit_Price__c = this.unitPrice; // copy the price from the part
        this.template.querySelector('lightning-record-edit-form').submit(fields);
    }

    handleSuccess() {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Part added',
                message: 'The part was added to this job.',
                variant: 'success'
            })
        );
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    handleError(event) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Could not add part',
                message: event.detail.detail || event.detail.message,
                variant: 'error'
            })
        );
    }

    handleCancel() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }
}