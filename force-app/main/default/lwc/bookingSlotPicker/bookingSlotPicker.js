import { LightningElement, api, wire } from 'lwc';
import getBranches from '@salesforce/apex/BookingSlotController.getBranches';

export default class BookingSlotPicker extends LightningElement {
    branchId;
    slotDate;
    selectedLabel;
    branchOptions = [];
    branchError;

    @wire(getBranches)
    wiredBranches({ data, error }) {
        if (data) {
            this.branchOptions = data.map((b) => ({ label: b.Name, value: b.Id }));
            this.branchError = undefined;
        } else if (error) {
            this.branchOptions = [];
            this.branchError = error;
        }
    }

    handleBranchChange(event) {
        this.branchId = event.detail.value;
        this.resetSelection();
    }

    handleDateChange(event) {
        this.slotDate = event.detail.value;
        this.resetSelection();
    }

    handleSlotSelect(event) {
        this.selectedLabel = event.detail.label;
    }

    @api
    clearSelection() {
        this.resetSelection();
    }

    resetSelection() {
        this.selectedLabel = undefined;
        const list = this.template.querySelector('c-slot-list');
        if (list) {
            list.clearSelection();
        }
    }

    get today() {
        const d = new Date();
        const month = String(d.getMonth() + 1).padStart(2, '0');
        const day = String(d.getDate()).padStart(2, '0');
        return `${d.getFullYear()}-${month}-${day}`;
    }

    get isPastDate() {
        return Boolean(this.slotDate) && this.slotDate < this.today;
    }

    get needsInput() {
        return !this.branchId || !this.slotDate;
    }

    get showSlots() {
        return !this.needsInput && !this.isPastDate;
    }

    get hasSelection() {
        return Boolean(this.selectedLabel);
    }

    get selectedText() {
        return `Selected: ${this.selectedLabel}`;
    }
}
