import { LightningElement, api } from 'lwc';

export default class DmsPortalDealerInventoryDetails extends LightningElement {
    @api productDetails;
    @api isProductDetails = false;

    closeSidePanel() {
        debugger;
        const closeEvent = new CustomEvent('closesidepanel', { detail: false });
        this.dispatchEvent(closeEvent);
    }
}