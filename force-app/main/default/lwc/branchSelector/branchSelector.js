import { LightningElement, wire } from 'lwc';
import { publish, MessageContext } from 'lightning/messageService';
import BRANCH_SELECTED from '@salesforce/messageChannel/BranchSelected__c';
import getBranches from '@salesforce/apex/BookingSlotController.getBranches';

export default class BranchSelector extends LightningElement {
    branchOptions = [];

    @wire(MessageContext)
    messageContext;

    @wire(getBranches)
    wiredBranches({ data }) {
        if (data) {
            this.branchOptions = data.map((b) => ({ label: b.Name, value: b.Id }));
        }
    }

    handleChange(event) {
        publish(this.messageContext, BRANCH_SELECTED, { branchId: event.detail.value });
    }
}