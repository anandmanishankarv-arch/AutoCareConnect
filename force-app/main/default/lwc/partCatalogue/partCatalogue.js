import { LightningElement, wire } from 'lwc';
import searchParts from '@salesforce/apex/PartCatalogueController.searchParts';

const COLUMNS = [
    { label: 'Part', fieldName: 'Name' },
    { label: 'SKU', fieldName: 'SKU__c' },
    { label: 'Unit Price', fieldName: 'Unit_Price__c', type: 'currency' },
    { label: 'Stock', fieldName: 'Stock__c', type: 'number' }
];
const DEBOUNCE_MS = 300;

export default class PartCatalogue extends LightningElement {
    columns = COLUMNS;
    pageSize = 2; // small on purpose: only a few parts exist
    searchTerm = '';
    pageNumber = 1;
    pageData;
    error;
    loading = true;
    timer;

    @wire(searchParts, {
        searchTerm: '$searchTerm',
        pageSize: '$pageSize',
        pageNumber: '$pageNumber'
    })
    wiredParts({ data, error }) {
        if (data) {
            this.pageData = data;
            this.error = undefined;
            this.loading = false;
        } else if (error) {
            this.pageData = undefined;
            this.error = error;
            this.loading = false;
        }
    }

    handleSearch(event) {
        const value = event.target.value;
        clearTimeout(this.timer); // restart the wait on every keystroke
        this.timer = setTimeout(() => {
            if (value !== this.searchTerm) {
                this.loading = true;
                this.pageNumber = 1; // a new search starts on page 1
                this.searchTerm = value;
            }
        }, DEBOUNCE_MS);
    }

    handlePrevious() {
        this.loading = true;
        this.pageNumber -= 1;
    }

    handleNext() {
        this.loading = true;
        this.pageNumber += 1;
    }

    disconnectedCallback() {
        clearTimeout(this.timer);
    }

    get rows() {
        return this.pageData ? this.pageData.parts : [];
    }
    get total() {
        return this.pageData ? this.pageData.total : 0;
    }
    get totalPages() {
        return Math.max(1, Math.ceil(this.total / this.pageSize));
    }
    get hasError() {
        return !!this.error;
    }
    get errorMessage() {
        return this.error && this.error.body ? this.error.body.message : 'Something went wrong.';
    }
    get isEmpty() {
        return !this.loading && !this.hasError && this.total === 0;
    }
    get hasRows() {
        return !this.hasError && this.rows.length > 0;
    }
    get isFirstPage() {
        return this.pageNumber <= 1;
    }
    get isLastPage() {
        return this.pageNumber >= this.totalPages;
    }
    get pageLabel() {
        return 'Page ' + this.pageNumber + ' of ' + this.totalPages + ' (' + this.total + ' parts)';
    }
}
