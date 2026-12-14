import { LightningElement, api, wire } from 'lwc';
import getJobs from '@salesforce/apex/VehicleServiceHistoryController.getJobs';

const COLUMNS = [
    { label: 'Job', fieldName: 'jobUrl', type: 'url', sortable: true,
      typeAttributes: { label: { fieldName: 'jobNumber' }, target: '_self' } },
    { label: 'Status', fieldName: 'status', sortable: true },
    { label: 'Estimate', fieldName: 'amount', type: 'currency', sortable: true },
    { label: 'Branch', fieldName: 'branch', sortable: true },
    { label: 'Created', fieldName: 'created', type: 'date', sortable: true }
];

export default class VehicleServiceHistory extends LightningElement {
    @api recordId;
    columns = COLUMNS;
    rows = [];
    error;
    loaded = false;
    sortedBy = 'created';
    sortedDirection = 'desc';

    @wire(getJobs, { vehicleId: '$recordId' })
    wiredJobs({ data, error }) {
        if (data) {
            const mapped = data.map((j) => ({
                Id: j.Id,
                jobNumber: j.Name,
                jobUrl: '/lightning/r/Service_Job__c/' + j.Id + '/view',
                status: j.Status__c,
                amount: j.Estimate_Amount__c,
                branch: j.Branch__r ? j.Branch__r.Name : '',
                created: j.CreatedDate
            }));
            this.rows = this.sortRows(mapped, this.sortedBy, this.sortedDirection);
            this.error = undefined;
            this.loaded = true;
        } else if (error) {
            this.rows = [];
            this.error = error;
            this.loaded = true;
        }
    }

    handleSort(event) {
        this.sortedBy = event.detail.fieldName;
        this.sortedDirection = event.detail.sortDirection;
        this.rows = this.sortRows(this.rows, this.sortedBy, this.sortedDirection);
    }

    sortRows(rows, field, direction) {
        const key = field === 'jobUrl' ? 'jobNumber' : field;
        const factor = direction === 'asc' ? 1 : -1;
        return [...rows].sort((a, b) => {
            const x = a[key] ?? '';
            const y = b[key] ?? '';
            if (x > y) return factor;
            if (x < y) return -factor;
            return 0;
        });
    }

    get isLoading() { return !this.loaded; }
    get hasRows() { return this.rows.length > 0; }
}