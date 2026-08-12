import { LightningElement, track, wire,api } from 'lwc';
import { CloseActionScreenEvent } from 'lightning/actions';
import { CurrentPageReference } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getCaseInitData from '@salesforce/apex/CreateCaseFromAccountController.getCaseInitData';
import getProductDetails from '@salesforce/apex/CreateCaseFromAccountController.getProductDetails';
import saveCaseAndProducts from '@salesforce/apex/CreateCaseFromAccountController.saveCaseAndProducts';
import userId from '@salesforce/user/Id';

export default class CreateCaseQuickAction extends LightningElement {
    
     recordId;
     userId = userId;
    @track isModalOpen = true;
    @track isSecondScreen = false;  
    @track contactPhone = '';
    @track caseRecord = {};
    @track loggedInUserName = '';
    @track contactOptions = [];
    @track salesChannel;
    @track department;
    @track region;
    @track shippingAddresses = [];
    @track selectedShippingId = '';
    @track selectedShippingAddress = '';

    @track productRows = [
        { id: 1, productId: '', productName: '', sku: '', family: '' }
    ];
    rowIdCounter = 2;



    @wire(CurrentPageReference)
    getPageRef(pageRef) {
        
        if (!pageRef) {
            return;
        }
 
        const recordId =
            pageRef.state?.recordId ||
            pageRef.attributes?.recordId;
 
        if (recordId && recordId !== this.recordId) {
            this.recordId = recordId;
        }
        this.loadInitData();
    }

    @track productSegmentOptions = [
        { label: 'Tiling solutions', value: 'Tiling solutions' },
        { label: 'Waterproofing', value: 'Waterproofing' },
        { label: 'Flooring Solutions', value: 'Flooring Solutions' },
        { label: 'Flooring Adhesives for Vinly,carpet etc', value: 'Flooring Adhesives for Vinly,carpet etc' },
        { label: 'Concrete Repair & Protection', value: 'Concrete Repair & Protection' }
    ];
    @track filteredSubSegmentOptions = [];
    @track filteredAreaOptions = [];

    loadInitData() {
        getCaseInitData({ accountId: this.recordId })
            .then(result => {
                this.loggedInUserName = result.loggedInUserName; 
                this.contactOptions = result.contacts.map(c => ({ label: c.Name, value: c.Id, phone: c.Phone }));
                this.salesChannel = result.salesChannel;
                this.department = result.department;
                this.region = result.region;
                this.shippingAddresses = result.shippingAddresses.map((addr, idx) => ({
                    ...addr,
                    isChecked: idx === 0,
                    id: addr.id || String(idx),
                    cardClass:idx === 0 ? 'address-card selected-card' : 'address-card'
                }));
                this.selectedShippingId = this.shippingAddresses.length ? this.shippingAddresses[0].id : '';
                this.handleAdress();            

            })
            .catch(error => {
                this.showToast('Error', error.body && error.body.message ? error.body.message : 'Unknown error', 'error');
            });
    }
  

    handleAddressSelect(event) {
        this.selectedShippingId = event.target.value;
        this.handleAdress();
       
    }
    handleAddressSelectMobile(event){
        const selectedId = event.currentTarget.dataset.id;
        this.selectedShippingId = selectedId;
        this.handleAdress();        
    }
    handleAdress(){
         this.shippingAddresses = this.shippingAddresses.map(addr => ({
            ...addr,
            isChecked: addr.id === this.selectedShippingId,
            cardClass: addr.id === this.selectedShippingId ? 'address-card selected-card' : 'address-card'
        }));

        const selectedAddr = this.shippingAddresses.find(addr => addr.id === this.selectedShippingId);

        if (selectedAddr) {
            this.selectedShippingAddress = selectedAddr.address;

            this.caseRecord.Address__c = {
                street: selectedAddr.street || '',
                city: selectedAddr.city || '',
                state: selectedAddr.state || '',
                postalCode: selectedAddr.postalCode || '',
                country: selectedAddr.country || ''
            };
        } else {
            this.caseRecord.Address__c = null;
        }

        console.log('Selected Address for Case =>', JSON.stringify(this.caseRecord.Address__c));
    }
    handleInputChange(event) {
        const field = event.target.dataset.field;
        this.caseRecord[field] = event.target.value;
        if (field === 'ContactId') {
            const contact = this.contactOptions.find(c => c.value === event.target.value);
            this.contactPhone = contact ? contact.phone : '';
          //  this.caseRecord.ContactPhone = this.contactPhone;
        }
    }

    handleProductSegmentChange(event) {
        const value = event.detail.value;
        this.caseRecord.Product_Segement__c = value;
        if (value === 'Tiling solutions') {
            this.filteredSubSegmentOptions = [
                { label: 'Tile Grouts', value: 'Tile Grouts' },
                { label: 'Tile Adhesives', value: 'Tile Adhesives' },
                { label: 'Tile care ( sealers/Cleaners)', value: 'Tile care ( sealers/Cleaners)' }
            ];
        } else if (value === 'Waterproofing') {
            this.filteredSubSegmentOptions = [{ label: 'Waterproofing', value: 'Waterproofing' }];
        }else if (value === 'Flooring Solutions') {
            this.filteredSubSegmentOptions = [{ label: 'Flooring Solutions', value: 'Flooring Solutions' }];
        }else if (value === 'Flooring Adhesives for Vinly,carpet etc') {
            this.filteredSubSegmentOptions = [{ label: 'Flooring Adhesives for Vinly,carpet etc', value: 'Flooring Adhesives for Vinly,carpet etc' }];
        }else if (value === 'Concrete Repair & Protection') {
            this.filteredSubSegmentOptions = [{ label: 'Concrete Repair & Protection', value: 'Concrete Repair & Protection' }];
        } else {
            this.filteredSubSegmentOptions = [];
        }
    }

    handleSubSegmentChange(event) {
        const value = event.detail.value;
        this.caseRecord.Product_Sub_Segement__c = value;
        if (value === 'Tile Grouts') {
            this.filteredAreaOptions = [
                { label: 'Other', value: 'Other' },
                { label: 'Artificial/Engineered Stone', value: 'Artificial/Engineered Stone' },
                { label: 'Sand Stone', value: 'Sand Stone' },
                { label: 'Marble', value: 'Marble' },
                { label: 'Granite Stone', value: 'Granite Stone' },
                { label: 'Paver Tile/Stone', value: 'Paver Tile/Stone' },
                { label: 'Clay Tile', value: 'Clay Tile' },
                { label: 'Industrial/Acid Resistance Tile', value: 'Industrial/Acid Resistance Tile' },
                { label: 'Italian Marble', value: 'Italian Marble' },
                { label: 'Glass Mosaic Tile', value: 'Glass Mosaic Tile' },
                { label: 'Vitrified Tile', value: 'Vitrified Tile' },
                { label: 'Ceramic Tiles', value: 'Ceramic Tiles' }
            ];
        }else if (value === 'Tile Adhesives') {
            this.filteredAreaOptions = [
                { label: 'Other', value: 'Other' },
                { label: 'Polymer modified mortar/Screed', value: 'Polymer modified mortar/Screed' },
                { label: 'Cementitious - Plaster/ screed', value: 'Cementitious - Plaster/ screed' },
                { label: 'Metal', value: 'Metal' },
                { label: 'Fibre cement board', value: 'Fibre cement board' },
                { label: 'Wooden/MDF Board', value: 'Wooden/MDF Board' },
                { label: 'Gypsum Board', value: 'Gypsum Board' },
                { label: 'Concrete shear Wall (Mivon) Aluminium shutter', value: 'Concrete shear Wall (Mivon) Aluminium shutter' },
                { label: 'Concrete Wall Regular', value: 'Concrete Wall Regular' },
                { label: 'Concrete Floor', value: 'Concrete Floor' },
                { label: 'Flexible Substrates - Dry Wall', value: 'Flexible Substrates - Dry Wall' },
                { label: 'Concrete + Curing Compound', value: 'Concrete + Curing Compound' },
                { label: 'Blockwork', value: 'Blockwork' },
                { label: 'Waterproofing Coating - PU', value: 'Waterproofing Coating - PU' },
                { label: 'Waterproofing Coating - Cementitious/Acrylic', value: 'Waterproofing Coating - Cementitious/Acrylic' },
                { label: 'Tile on Tile', value: 'Tile on Tile' }
            ];
        }else if (value === 'Tile care ( sealers/Cleaners)') {
            this.filteredAreaOptions = [
                { label: 'Other', value: 'Other' },
                { label: 'Artificial/Engineered Stone', value: 'Artificial/Engineered Stone' },
                { label: 'Sand Stone', value: 'Sand Stone' },
                { label: 'Marble', value: 'Marble' },
                { label: 'Granite Stone', value: 'Granite Stone' },
                { label: 'Paver Tile/Stone', value: 'Paver Tile/Stone' },
                { label: 'Clay Tile', value: 'Clay Tile' },
                { label: 'Industrial/Acid Resistance Tile', value: 'Industrial/Acid Resistance Tile' },
                { label: 'Italian Marble', value: 'Italian Marble' },
                { label: 'Glass Mosaic Tile', value: 'Glass Mosaic Tile' },
                { label: 'Vitrified Tile', value: 'Vitrified Tile' },
                { label: 'Ceramic Tiles', value: 'Ceramic Tiles' }
            ];
        }else if (value === 'Waterproofing') {
            this.filteredAreaOptions = [
                { label: 'Flexible Substrates - Dry Wall', value: 'Flexible Substrates - Dry Wall' },
                { label: 'Concrete Floor', value: 'Concrete Wall Regular' },
                { label: 'Concrete shear Wall (Mivon) Aluminium shutter', value: 'Concrete shear Wall (Mivon) Aluminium shutter' },
                { label: 'Under Raft', value: 'Under Raft' },
                { label: 'Retaining wall', value: 'Retaining wall' },
                { label: 'Old Mosaic/Marble/Floor tiles', value: 'Old Mosaic/Marble/Floor tiles' },
                { label: 'Isolated Footings', value: 'Isolated Footings' },
                { label: 'Gypsum Board', value: 'Gypsum Board' },
                { label: 'Wooden/MDF Board', value: 'Wooden/MDF Board' },
                { label: 'Fibre cement board', value: 'Fibre cement board' },
                { label: 'Metal', value: 'Metal' },
                { label: 'Cementitious - Plaster/ screed', value: 'Cementitious - Plaster/ screed' },
                { label: 'Polymer modified mortar/Screed', value: 'Polymer modified mortar/Screed' }
            ];
        }else if (value === 'Flooring Solutions') {
            this.filteredAreaOptions = [
                { label: 'Metal', value: 'Metal' },
                { label: 'Cementitious - Plaster/ screed', value: 'Cementitious - Plaster/ screed' },
                { label: 'Concrete Floor - VDF', value: 'Concrete Floor - VDF' },
                { label: 'Polymer modified mortar/Screed', value: 'Polymer modified mortar/Screed' },
                { label: 'Cementitious Wall- Plaster/Render', value: 'Cementitious Wall- Plaster/Render' },
                { label: 'Concrete Floor Manual Finish', value: 'Concrete Floor Manual Finish' },
                { label: 'Other', value: 'Other' }
                
            ];
        }else if (value === 'Flooring Adhesives for Vinly,carpet etc') {
            this.filteredAreaOptions = [
                { label: 'Metal', value: 'Metal' },
                { label: 'Cementitious - Plaster/ screed', value: 'Cementitious - Plaster/ screed' },
                { label: 'Concrete Floor - VDF', value: 'Concrete Floor - VDF' },
                { label: 'Polymer modified mortar/Screed', value: 'Polymer modified mortar/Screed' },
                { label: 'Concrete Floor Manual Finish', value: 'Concrete Floor Manual Finish' },
                { label: 'Other', value: 'Other' }
                
            ];
        }else if (value === 'Concrete Repair & Protection') {
            this.filteredAreaOptions = [
                { label: 'Cementitious Grout', value: 'Cementitious Grout' },
                { label: 'Epoxy Grout', value: 'Epoxy Grout' },
                { label: 'Structural Repair', value: 'Structural Repair' },
                { label: 'Chemical Anchor', value: 'Chemical Anchor' },
                { label: 'Epoxy Injection', value: 'Epoxy Injection' },
                { label: 'Concrete Protection', value: 'Concrete Protection' },
                { label: 'Other', value: 'Other' }
                
            ];
        }else {
            this.filteredAreaOptions = [];
        }
    }
    handleNext() {
        if(this.caseRecord.Visit_Date_Time__c == null || this.caseRecord.Visit_Date_Time__c == '') {
            this.showToast('Error', 'Please select a date and time', 'error');
            return;
        }
        if(this.selectedShippingId == null || this.selectedShippingId == '') {
            this.showToast('Error', 'Please select a shipping address', 'error');
            return;
        }
        this.isSecondScreen = true;
    }
    handleAddRow() {
        this.productRows = [
            ...this.productRows,
            { id: this.rowIdCounter++, productId: '', productName: '', sku: '', family: '' }
        ];
    }
    handleDeleteRow(event) {
        if(this.productRows.length === 1) {
            this.showToast('Error', 'Please add at least one Product', 'error');
            return;
        }
        const rowId = Number(event.target.dataset.rowid);
        this.productRows = this.productRows.filter(row => row.id !== rowId);
    }
    async handleProductLookUpChange(event) {
        const rowId = Number(event.target.dataset.rowid);
         const productId = event.detail.recordId;
        try {
            if(!productId){
                this.productRows = this.productRows.map(row =>
                row.id === rowId
                    ? {
                        ...row,
                        productId: '',
                        productName: '',
                        productCode: '',
                        family: ''
                    }
                    : row
                );
                return;
                    
            }
            const details = await getProductDetails({ productId });
            this.productRows = this.productRows.map(row =>
                row.id === rowId
                    ? { ...row, productId, productName: details.Name, productCode: details.ProductCode, family: details.Family }
                    : row
            );
        } catch (error) {
            this.showToast('Error', 'Could not fetch product details', 'error');
        }
    }

    closeModal() {
        this.dispatchEvent(new CloseActionScreenEvent());
        this.isModalOpen = false;
    }
    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

async handleSave() {
    try {
        const inValid = this.productRows.some(row => !row.productId);
        if(inValid) {
            this.showToast('Error', 'Please select a product', 'error');
            return;
        }
        this.caseRecord.Request_raised_by__c = this.userId;
        this.caseRecord.Region__c = this.region;  
        this.caseRecord.Sales_Channel__c = this.salesChannel;
        
        const prodPayload = this.productRows.map(row => ({productId: row.productId}));
        const caseId = await saveCaseAndProducts({
            accountId: this.recordId,
            caseData: this.caseRecord,
            productRows: prodPayload
        });
        this.showToast('Success', 'Case and Product details saved!', 'success');
        this.closeModal();
        this.closeQuickAction();
    } catch (error) {
        this.showToast('Error', error.body && error.body.message ? error.body.message : 'Unknown error', 'error');
    }
}
    closeQuickAction() {
        this.dispatchEvent(
            new CustomEvent('closeaction', {
                bubbles: true,
                composed: true
            })
        );
    }
}