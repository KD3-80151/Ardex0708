import { LightningElement, wire, track, api } from 'lwc';
import { CloseActionScreenEvent } from 'lightning/actions';
import { NavigationMixin } from 'lightning/navigation';
import { encodeDefaultFieldValues } from 'lightning/pageReferenceUtils';
import getAccDetails from '@salesforce/apex/createProjectOnAccountController.getAccDetails';

export default class CreateProjectOnAccount extends NavigationMixin(LightningElement) {
    @api recordId;
    @track acc;
    // @track accAdress;
    @track shipAddresses = [];
    @track compoundShipAddr;
    @track selectedShipAddress;
    @track projectScreen = false;
    @track noShipAddr = false;
    @track stateMap;
    @track countryMap;
    @track isNextDisabled = true;
    @track financeApproved;

    @wire(getAccDetails, {recordId: '$recordId'})
    wiredResults(result){
        debugger;
        console.log('wire result --->', JSON.stringify(result));
        if(result.data){
            console.log('Received data:', JSON.stringify(result.data));
            console.log('stateMap:', JSON.stringify(result.data.stateMap));
            console.log('countryMap:', JSON.stringify(result.data.countryMap));
            console.log('account:', JSON.stringify(result.data.acc));
            this.stateMap = result.data.stateMap;
            this.countryMap = result.data.countryMap;
            if(result.data.shipAddresses.length > 0){
                this.compoundShipAddr = result.data.shipAddresses;
                this.shipAddresses = result.data.shipAddresses.map(addr => {
                    let shipAddr = addr.address;
                    let formattedShipAddr = shipAddr
                        ? [
                            shipAddr.street,
                            shipAddr.city,
                            shipAddr.state,
                            shipAddr.postalCode,
                            shipAddr.country
                        ]
                        .filter(part => part)
                        .join(', ')
                        : '';
                    console.log('formattedShipAddr ---> ' + formattedShipAddr);
                    return {
                        Id : addr.Id,
                        address : formattedShipAddr,
                        selected : false
                    }
                });
            } else {
                this.noShipAddr = true;
            }
            this.acc = result.data.acc;
            this.financeApproved = result.data.acc.Finance_Approval_Status__c ? (result.data.acc.Finance_Approval_Status__c == 'Approved' ? true : false) : false;
            // console.log('accAdress ---> ' + this.accAdress);
            console.log('acc ---> ' + JSON.stringify(this.acc));
            // if(this.acc.ShippingAddress){
            //     this.isNextDisabled = false;
            // }
        }else if(result.error){
            console.log(result.error);
        }
    }

    handleSelect(event) {
        const selectedId = event.target.dataset.id;
        this.shipAddresses = this.shipAddresses.map(addr => ({
            ...addr,
            selected: addr.Id === selectedId
        }));
        const selected = this.compoundShipAddr.find(addr => addr.Id === selectedId);
        if (selected) {
            this.selectedShipAddress = selected.address;
            console.log('Selected Shipping Address:', this.selectedShipAddress);
        }
        if (this.selectedShipAddress) {
            this.isNextDisabled = false;
        }
    }

    handleCancel() {
        this.closeQuickAction();
    }

    handleNext() {
        debugger;
        const shipping = this.selectedShipAddress;
        const defaultValues = encodeDefaultFieldValues({
            'Account__c': this.recordId,
            'GST_Number__c': this.acc.GST_Number__c || '',
            'Project_Location__Street__s': shipping.street || '',
            'Project_Location__City__s': shipping.city || '',
            'Project_Location__StateCode__s': this.stateMap[shipping.state] || '',
            'Project_Location__PostalCode__s': shipping.postalCode || '',
            'Project_Location__CountryCode__s': this.countryMap[shipping.country] || ''
        });
        this[NavigationMixin.Navigate]({
            type: 'standard__objectPage',
            attributes: {
                objectApiName: 'Project__c',
                actionName: 'new'
            },
            state: {
                defaultFieldValues: defaultValues
            }
        });
    }

    closeQuickAction() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }
}