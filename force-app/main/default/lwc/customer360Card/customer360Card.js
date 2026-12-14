import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import NAME_FIELD from '@salesforce/schema/Contact.Name';
import EMAIL_FIELD from '@salesforce/schema/Contact.Email';
import PHONE_FIELD from '@salesforce/schema/Contact.Phone';
import getSummary from '@salesforce/apex/CustomerSummaryController.getSummary';

export default class Customer360Card extends LightningElement {
    @api recordId;

    @wire(getRecord, { recordId: '$recordId', fields: [NAME_FIELD, EMAIL_FIELD, PHONE_FIELD] })
    contact;

    @wire(getSummary, { contactId: '$recordId' })
    summary;

    get name() { return getFieldValue(this.contact.data, NAME_FIELD); }
    get email() { return getFieldValue(this.contact.data, EMAIL_FIELD); }
    get phone() { return getFieldValue(this.contact.data, PHONE_FIELD); }
    get vehicleCount() { return this.summary.data ? this.summary.data.vehicleCount : 0; }
    get openJobs() { return this.summary.data ? this.summary.data.openJobs : 0; }
    get lastServiceDate() { return this.summary.data ? this.summary.data.lastServiceDate : null; }
    get hasError() { return Boolean(this.contact.error || this.summary.error); }
}