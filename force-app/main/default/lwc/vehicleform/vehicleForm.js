import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getObjectInfo, getPicklistValues } from 'lightning/uiObjectInfoApi';
import VEHICLE_OBJECT from '@salesforce/schema/Vehicle__c';
import MAKE_FIELD from '@salesforce/schema/Vehicle__c.Make__c';
import MODEL_FIELD from '@salesforce/schema/Vehicle__c.Model__c';

export default class VehicleForm extends NavigationMixin(LightningElement) {
    make;
    model;
    errorMessage = '';
    boundaryError;

    @wire(getObjectInfo, { objectApiName: VEHICLE_OBJECT })
    objectInfo;

    // both picklist wires wait until the record type Id is known
    @wire(getPicklistValues, { recordTypeId: '$recordTypeId', fieldApiName: MAKE_FIELD })
    makeValues;

    @wire(getPicklistValues, { recordTypeId: '$recordTypeId', fieldApiName: MODEL_FIELD })
    modelValues;

    get recordTypeId() {
        return this.objectInfo.data ? this.objectInfo.data.defaultRecordTypeId : undefined;
    }

    get makeOptions() {
        return this.makeValues.data ? this.makeValues.data.values : [];
    }

    get modelOptions() {
        const data = this.modelValues.data;
        if (!data || !this.make) {
            return [];
        }
        // controllerValues maps each Make to a number; validFor lists the numbers a Model belongs to
        const key = data.controllerValues[this.make];
        return data.values.filter((item) => item.validFor.includes(key));
    }

    get modelDisabled() {
        return this.modelOptions.length === 0;
    }

    get hasLoadError() {
        return !!(this.objectInfo.error || this.makeValues.error || this.modelValues.error);
    }

    handleMakeChange(event) {
        this.make = event.detail.value;
        this.model = undefined; // the old Model may not belong to the new Make
    }

    handleModelChange(event) {
        this.model = event.detail.value;
    }

    handleSubmit(event) {
        event.preventDefault();
        this.errorMessage = '';
        if (!this.make || !this.model) {
            this.errorMessage = 'Select a Make and a Model.';
            return;
        }
        const fields = { ...event.detail.fields, Make__c: this.make, Model__c: this.model };
        this.template.querySelector('lightning-record-edit-form').submit(fields);
    }

    handleSuccess(event) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Vehicle created',
                message: 'The vehicle was saved.',
                variant: 'success'
            })
        );
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: event.detail.id,
                objectApiName: 'Vehicle__c',
                actionName: 'view'
            }
        });
    }

    handleError(event) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Could not save vehicle',
                message: event.detail.detail || event.detail.message,
                variant: 'error'
            })
        );
    }

    handleCancel() {
        this.make = undefined;
        this.model = undefined;
        this.errorMessage = '';
        this.template.querySelectorAll('lightning-input-field').forEach((field) => field.reset());
    }

    // catches errors thrown while rendering this component's children
    errorCallback(error) {
        this.boundaryError = error && error.message ? error.message : 'Unexpected error.';
    }
}