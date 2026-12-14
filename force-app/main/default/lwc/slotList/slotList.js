import { LightningElement, api, wire } from 'lwc';
import getSlots from '@salesforce/apex/BookingSlotController.getSlots';

export default class SlotList extends LightningElement {
    @api branchId;
    @api slotDate;

    slots = [];
    error;
    loaded = false;
    selectedHour;

    @wire(getSlots, { branchId: '$branchId', slotDate: '$slotDate' })
    wiredSlots({ data, error }) {
        if (data) {
            this.slots = data;
            this.error = undefined;
            this.loaded = true;
        } else if (error) {
            this.slots = [];
            this.error = error;
            this.loaded = true;
        }
    }

    @api
    clearSelection() {
        this.selectedHour = undefined;
    }

    handleSelect(event) {
        const hour = Number(event.target.dataset.hour);
        const slot = this.slots.find((s) => s.hour === hour);
        if (!slot || slot.taken) {
            return;
        }
        this.selectedHour = hour;
        this.dispatchEvent(
            new CustomEvent('slotselect', {
                detail: { hour: slot.hour, label: slot.label }
            })
        );
    }

    get displaySlots() {
        return this.slots.map((s) => ({
            hour: s.hour,
            label: s.label,
            disabled: s.taken,
            variant: s.hour === this.selectedHour ? 'brand' : 'neutral'
        }));
    }

    get isLoading() {
        return !this.loaded;
    }

    get hasFreeSlots() {
        return this.slots.some((s) => !s.taken);
    }

    get errorMessage() {
        const body = this.error && this.error.body;
        return (body && body.message) || 'Could not load slots.';
    }
}
