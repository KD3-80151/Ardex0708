import { LightningElement, api } from 'lwc';

const ITEMS = [
    { mode: 'product', label: 'Product Master Update', hint: 'SKU · Family · Tax · Kit · Color', icon: 'utility:product' },
    { mode: 'cogs', label: 'Invoice COGS Update', hint: 'COGS on invoice lines', icon: 'utility:moneybag' },
    { mode: 'pending', label: 'Outstanding Pending Amount Update', hint: 'Pending amount by invoice', icon: 'utility:currency' },
    { mode: 'scheme', label: 'Scheme Upload', hint: 'Scheme details', icon: 'utility:moneybag' }
];

export default class DataUploadSidebar extends LightningElement {
    @api activeMode = 'product';

    get items() {
        return ITEMS.map((it) => ({
            ...it,
            cls: it.mode === this.activeMode ? 'du-nav-item du-nav-active' : 'du-nav-item'
        }));
    }

    handleClick(event) {
        const mode = event.currentTarget.dataset.mode;
        this.dispatchEvent(new CustomEvent('select', { detail: { mode } }));
    }
}