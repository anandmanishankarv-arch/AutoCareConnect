import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import STATUS_FIELD from '@salesforce/schema/Service_Job__c.Status__c';

const STAGES = ['Booked', 'Checked In', 'In Progress', 'Awaiting Approval', 'Ready', 'Delivered'];

export default class JobProgressTracker extends LightningElement {
    @api recordId;

    @wire(getRecord, { recordId: '$recordId', fields: [STATUS_FIELD] })
    job;

    get status() {
        return this.job.data ? getFieldValue(this.job.data, STATUS_FIELD) : undefined;
    }

    get hasError() {
        return Boolean(this.job.error);
    }

    get isCancelled() {
        return this.status === 'Cancelled';
    }

    get isTracked() {
        return STAGES.includes(this.status);
    }

    get stages() {
        const current = STAGES.indexOf(this.status);
        return STAGES.map((name, index) => {
            let state = 'upcoming';
            if (index < current) {
                state = 'done';
            } else if (index === current) {
                state = 'current';
            }
            return { name, cssClass: 'job-stage job-stage-' + state };
        });
    }
}