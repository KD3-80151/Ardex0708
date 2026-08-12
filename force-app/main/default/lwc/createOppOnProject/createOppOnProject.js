import { LightningElement, wire, track, api } from 'lwc';
import { CloseActionScreenEvent } from 'lightning/actions';
import { NavigationMixin } from 'lightning/navigation';
import { encodeDefaultFieldValues } from 'lightning/pageReferenceUtils';
import getAddDetails from '@salesforce/apex/createOppOnProjectController.getAddDetails';
import getAssociatedAccounts from '@salesforce/apex/createOppOnProjectController.getAssociatedAccounts';

export default class CreateOppOnProject extends NavigationMixin(LightningElement) {
    @api recordId;
    @track acc;
    @track billAddress;
    @track shipAddresses = [];
    @track compoundBillAddr;
    @track compoundShipAddr;
    @track proj;
    @track isNextDisabled = true;
    @track isNextDisabled1 = true;
    @track selectedBillAddr = true;
    @track noBillAddr = false;
    @track noShipAddr = false;
    @track selectedShipAddress;
    @track stateMap;
    @track countryMap;
    mainBillingKey = 'account-billing-address';
    @track firstScreen = true;

     @track associatedAccounts = [];
    selectedAssociatedAccountId;


    @wire(getAddDetails, {recordId: '$recordId'})
    wiredResults(result){
        debugger;
        if(result.data){
            console.log('Received data:', JSON.stringify(result.data));
            console.log('stateMap:', JSON.stringify(result.data.stateMap));
            console.log('countryMap:', JSON.stringify(result.data.countryMap));
            console.log('account:', JSON.stringify(result.data.acc));
            this.stateMap = result.data.stateMap;
            this.countryMap = result.data.countryMap;
           this.proj = result.data.proj;
            if(result.data.billAddress){
                this.compoundBillAddr = result.data.billAddress;
                let addr = result.data.billAddress;
                this.billAddress = addr
                    ? [
                        addr.street,
                        addr.city,
                        addr.state,
                        addr.postalCode,
                        addr.country
                    ]
                    .filter(part => part) // removes null/undefined/empty parts
                    .join(', ')
                    : '';
                console.log('billAddress ---> ' + this.billAddress);
            } else {
                this.noBillAddr = true;
            }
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
                        selected : false,
                        source: addr.source || 'Account' 
                    }
                });
            } else {
                this.noShipAddr = true;
            }
        }else if(result.error){
            console.log(result.error);
        }
    }


     @wire(getAssociatedAccounts, { recordId: '$recordId' })
wiredAccounts({ error, data }) {
    if (data) {
        this.associatedAccounts = data.map(acc => {
            const hasRecordType = acc.Associated_Account__r &&
                                  acc.Associated_Account__r.RecordType &&
                                  acc.Associated_Account__r.RecordType.Name;
            return {
                ...acc,
                isSelected: false,
                hasRecordType: hasRecordType,
                recordTypeName: hasRecordType ? acc.Associated_Account__r.RecordType.Name : '',
                source: 'Account' 
            };
        });
    } else if (error) {
        console.error('Error fetching associated accounts:', error);
    }
    console.log('this.associatedAccounts==>', JSON.stringify(this.associatedAccounts));
}


    get radioOptions() {
    return this.associatedAccounts.map(item => ({
        label: `${item.Associated_Account__r.Name} (${item.Associated_Account__r.RecordType.Name})`,
        value: item.Id
    }));
}


    handleSelection(event) {
        debugger;
        const selectedId = event.target.dataset.id;
        this.selectedAssociatedAccountId = selectedId;

        this.associatedAccounts = this.associatedAccounts.map(acc => ({
            ...acc,
            isSelected: acc.Id === selectedId
        }));
        this.isNextDisabled1 = false;
    }

    handleNext1(){
        debugger;
        this.firstScreen = false;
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
        if(this.compoundBillAddr && this.selectedShipAddress){
            this.isNextDisabled = false;
        }

        // if (selectedId === 'account-billing') {
        //     this.selectedShipAddress = this.compoundBillAddr; 
        //     console.log('Selected Account Billing Address:', this.selectedShipAddress);
    
        //     this.shipAddresses = this.shipAddresses.map(addr => ({
        //         ...addr,
        //         selected: false
        //     }));
        // } else {
        //     const selected = this.compoundShipAddr.find(addr => addr.Id === selectedId);
        //     if (selected) {
        //         this.selectedShipAddress = selected.address;
        //         console.log('Selected Shipping Address:', this.selectedShipAddress);
        //     }
        // }

        if (this.selectedShipAddress) {
            this.isNextDisabled = false;
        }


    }

    handleCancel() {
        this.closeQuickAction();
    }

    handleNext() {
        debugger;
        let billing = this.compoundBillAddr || {};
        let shipping = this.selectedShipAddress || {};
        let futreDate = new Date();
        let month = futreDate.getMonth();
        futreDate.setMonth(month + 6);
        let defaultValues = encodeDefaultFieldValues({
            'StageName': 'New',
            'CloseDate': futreDate.toISOString().slice(0,10),
            'Project__c': this.recordId,
            'AccountId' : this.proj.Account__c || '',
            'Associated_Account__c' : this.selectedAssociatedAccountId || '',
            'Billing_Address__Street__s': billing.street || '',
            'Billing_Address__City__s': billing.city || '',
            'Billing_Address__StateCode__c': this.stateMap[billing.state] || '',
            'Billing_Address__PostalCode__s': billing.postalCode || '',
            'Billing_Address__CountryCode__s': this.countryMap[billing.country] || '',
            'Shipping_Address__Street__s': shipping.street || '',
            'Shipping_Address__City__s': shipping.city || '',
            'Shipping_Address__StateCode__c': this.stateMap[shipping.state] || '',
            'Shipping_Address__PostalCode__s': shipping.postalCode || '',
            'Shipping_Address__CountryCode__s': this.countryMap[shipping.country] || ''
        });
        this[NavigationMixin.Navigate]({
            type: 'standard__objectPage',
            attributes: {
                objectApiName: 'Opportunity',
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