import { createElement } from '@lwc/engine-dom';
import SlotList from 'c/slotList';
import getSlots from '@salesforce/apex/BookingSlotController.getSlots';

jest.mock(
    '@salesforce/apex/BookingSlotController.getSlots',
    () => {
        const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
        return { default: createApexTestWireAdapter(jest.fn()) };
    },
    { virtual: true }
);

const SLOTS = [
    { hour: 9, label: '09:00', taken: false },
    { hour: 10, label: '10:00', taken: true },
    { hour: 11, label: '11:00', taken: false }
];

const flushPromises = () => Promise.resolve();

function mount() {
    const element = createElement('c-slot-list', { is: SlotList });
    element.branchId = 'a00000000000001AAA';
    element.slotDate = '2030-01-01';
    document.body.appendChild(element);
    return element;
}

describe('c-slot-list', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it('shows one button per slot and disables taken slots', async () => {
        const element = mount();
        getSlots.emit(SLOTS);
        await flushPromises();

        const buttons = element.shadowRoot.querySelectorAll('lightning-button');
        expect(buttons.length).toBe(3);
        expect(buttons[1].disabled).toBe(true);
        expect(buttons[0].disabled).toBe(false);
    });

    it('fires slotselect with the chosen slot', async () => {
        const element = mount();
        const handler = jest.fn();
        element.addEventListener('slotselect', handler);
        getSlots.emit(SLOTS);
        await flushPromises();

        element.shadowRoot.querySelectorAll('lightning-button')[2].click();

        expect(handler).toHaveBeenCalledTimes(1);
        expect(handler.mock.calls[0][0].detail).toEqual({ hour: 11, label: '11:00' });
    });

    it('shows a message when every slot is taken', async () => {
        const element = mount();
        getSlots.emit(SLOTS.map((s) => ({ ...s, taken: true })));
        await flushPromises();

        expect(element.shadowRoot.querySelectorAll('lightning-button').length).toBe(0);
        expect(element.shadowRoot.textContent).toContain('No slots available');
    });

    it('shows the Apex error message', async () => {
        const element = mount();
        getSlots.error({ body: { message: 'Select today or a future date.' } });
        await flushPromises();

        expect(element.shadowRoot.textContent).toContain('Select today or a future date.');
    });
});
