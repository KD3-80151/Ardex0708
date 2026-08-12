import { LightningElement } from 'lwc';

export default class DataUploads extends LightningElement {
    selectedMode = 'product';
    handleSelect(event) { this.selectedMode = event.detail.mode; }

    get isScheme() { return this.selectedMode === 'scheme'; }
}