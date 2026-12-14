import { LightningElement, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { updateRecord } from 'lightning/uiRecordApi';
import { refreshApex } from '@salesforce/apex';
import getBranches from '@salesforce/apex/BookingSlotController.getBranches';
import getJobs from '@salesforce/apex/BranchJobBoardController.getJobs';

const STATUS_OPTIONS = [
    'Booked', 'Checked In', 'In Progress', 'Awaiting Approval', 'Ready',
    'Delivered', 'Cancelled', 'Claim Submitted', 'Claim Approved'
].map((s) => ({ label: s, value: s }));

const COLUMNS = [
    { label: 'Job', fieldName: 'Name' },
    { label: 'Vehicle', fieldName: 'vehicleName' },
    {
        label: 'Status',
        fieldName: 'Status__c',
        type: 'picklist',
        typeAttributes: {
            options: STATUS_OPTIONS,
            placeholder: 'Select status',
            context: { fieldName: 'Id' }
        }
    },
    { label: 'Estimate', fieldName: 'Estimate_Amount__c', type: 'currency' },
    { label: 'Due Date', fieldName: 'Due_Date__c', type: 'date-local' }
];

function errorText(e) {
    const body = e && e.body;
    if (!body) {
        return (e && e.message) || 'Unknown error';
    }
    if (body.output && body.output.errors && body.output.errors.length) {
        return body.output.errors.map((x) => x.message).join(', ');
    }
    return body.message || 'Unknown error';
}

export default class BranchJobBoard extends LightningElement {
    columns = COLUMNS;
    branchOptions = [];
    branchId;
    rows = [];
    draftValues = [];
    loaded = false;
    error;
    wiredJobsResult;

    @wire(getBranches)
    wiredBranches({ data }) {
        if (data) {
            this.branchOptions = data.map((b) => ({ label: b.Name, value: b.Id }));
        }
    }

    @wire(getJobs, { branchId: '$branchId' })
    wiredJobs(result) {
        this.wiredJobsResult = result;
        const { data, error } = result;
        if (data) {
            this.rows = this.buildRows(data);
            this.error = undefined;
            this.loaded = true;
        } else if (error) {
            this.rows = [];
            this.error = error;
            this.loaded = true;
        }
    }

    buildRows(data) {
        return data.map((job) => {
            const draft = this.draftValues.find((d) => d.Id === job.Id);
            return {
                ...job,
                vehicleName: job.Vehicle__r ? job.Vehicle__r.Name : '',
                Status__c: draft ? draft.Status__c : job.Status__c
            };
        });
    }

    handleBranchChange(event) {
        this.branchId = event.detail.value;
        this.draftValues = [];
        this.loaded = false;
    }

    handlePicklistChanged(event) {
        event.stopPropagation();
        const { context, value } = event.detail.data;
        const original = this.wiredJobsResult.data.find((j) => j.Id === context);
        const others = this.draftValues.filter((d) => d.Id !== context);
        this.draftValues =
            original && original.Status__c === value ? others : [...others, { Id: context, Status__c: value }];
        this.rows = this.buildRows(this.wiredJobsResult.data);
    }

    async handleSave(event) {
        const drafts = event.detail.draftValues;
        const results = await Promise.allSettled(
            drafts.map((d) => updateRecord({ fields: { ...d } }))
        );
        const saved = results.filter((r) => r.status === 'fulfilled').length;
        const failed = results.filter((r) => r.status === 'rejected');

        this.draftValues = drafts.filter((d, i) => results[i].status === 'rejected');

        if (saved > 0) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Jobs updated',
                    message: saved + ' job(s) saved.',
                    variant: 'success'
                })
            );
        }
        if (failed.length > 0) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Could not save ' + failed.length + ' job(s)',
                    message: errorText(failed[0].reason),
                    variant: 'error',
                    mode: 'sticky'
                })
            );
        }
        await refreshApex(this.wiredJobsResult);
    }

    handleCancel() {
        this.draftValues = [];
        this.rows = this.buildRows(this.wiredJobsResult.data);
    }

    get needsBranch() {
        return !this.branchId;
    }

    get isLoading() {
        return Boolean(this.branchId) && !this.loaded;
    }

    get isEmpty() {
        return Boolean(this.branchId) && this.loaded && !this.error && this.rows.length === 0;
    }

    get hasRows() {
        return this.rows.length > 0;
    }
}