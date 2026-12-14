import { LightningElement, wire } from 'lwc';
import { subscribe, unsubscribe, MessageContext } from 'lightning/messageService';
import BRANCH_SELECTED from '@salesforce/messageChannel/BranchSelected__c';
import getJobs from '@salesforce/apex/BranchJobBoardController.getJobs';

const COLUMNS = [
    { label: 'Job', fieldName: 'Name' },
    { label: 'Vehicle', fieldName: 'vehicleName' },
    { label: 'Status', fieldName: 'Status__c' },
    { label: 'Estimate', fieldName: 'Estimate_Amount__c', type: 'currency' },
    { label: 'Due Date', fieldName: 'Due_Date__c', type: 'date-local' }
];

export default class BranchJobsPanel extends LightningElement {
    columns = COLUMNS;
    branchId;
    rows = [];
    error;
    loaded = false;
    subscription = null;

    @wire(MessageContext)
    messageContext;

    @wire(getJobs, { branchId: '$branchId' })
    wiredJobs({ data, error }) {
        if (data) {
            this.rows = data.map((j) => ({
                ...j,
                vehicleName: j.Vehicle__r ? j.Vehicle__r.Name : ''
            }));
            this.error = undefined;
            this.loaded = true;
        } else if (error) {
            this.rows = [];
            this.error = error;
            this.loaded = true;
        }
    }

    connectedCallback() {
        if (!this.subscription) {
            this.subscription = subscribe(this.messageContext, BRANCH_SELECTED, (message) =>
                this.handleMessage(message)
            );
        }
    }

    disconnectedCallback() {
        unsubscribe(this.subscription);
        this.subscription = null;
    }

    handleMessage(message) {
        this.branchId = message.branchId || undefined;
        this.rows = [];
        this.error = undefined;
        this.loaded = !this.branchId;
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