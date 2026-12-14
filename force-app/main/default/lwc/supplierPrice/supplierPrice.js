import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import searchSupplier from '@salesforce/apex/SupplierPriceService.searchSupplier';
import PART_NAME from '@salesforce/schema/Part__c.Name';
import PART_PRICE from '@salesforce/schema/Part__c.Unit_Price__c';

export default class SupplierPrice extends LightningElement {
    @api recordId;

    typedTerm = '';
    termTouched = false;
    items = [];
    errorMessage = '';
    isLoading = false;
    hasSearched = false;

    @wire(getRecord, { recordId: '$recordId', fields: [PART_NAME, PART_PRICE] })
    part;

    get partName() {
        return getFieldValue(this.part.data, PART_NAME);
    }

    get storedPrice() {
        return getFieldValue(this.part.data, PART_PRICE);
    }

    // Until the user types, the box shows the part's own name
    get termValue() {
        return this.termTouched ? this.typedTerm : (this.partName || '');
    }

    get noMatch() {
        return this.hasSearched && !this.isLoading && !this.errorMessage && this.items.length === 0;
    }

    get hasItems() {
        return this.items.length > 0;
    }

    handleTermChange(event) {
        this.typedTerm = event.target.value;
        this.termTouched = true;
    }

    handleKeyUp(event) {
        if (event.key === 'Enter') {
            this.handleSearch();
        }
    }

    async handleSearch() {
        this.isLoading = true;
        this.errorMessage = '';
        this.items = [];
        try {
            this.items = await searchSupplier({ searchTerm: this.termValue });
        } catch (error) {
            this.errorMessage = error?.body?.message || 'Something went wrong.';
        } finally {
            this.isLoading = false;
            this.hasSearched = true;
        }
    }
}