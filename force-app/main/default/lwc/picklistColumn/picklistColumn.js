import { LightningElement, api } from 'lwc';

export default class PicklistColumn extends LightningElement {
    @api label;
    @api placeholder;
    @api options;
    @api value;
    @api context;

    handleChange(event) {
        this.dispatchEvent(
            new CustomEvent('picklistchanged', {
                composed: true,
                bubbles: true,
                cancelable: true,
                detail: { data: { context: this.context, value: event.detail.value } }
            })
        );
    }
}