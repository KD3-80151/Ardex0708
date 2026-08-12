import { LightningElement, track ,wire,api} from 'lwc';
import getCountryStateCodeMap from '@salesforce/apex/CaseCreation.getCountryStateCodeMap';
import getAccountAddresses from '@salesforce/apex/CaseCreation.getAccountAddresses';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { encodeDefaultFieldValues } from 'lightning/pageReferenceUtils';
import { CloseActionScreenEvent } from 'lightning/actions';
import { CurrentPageReference } from 'lightning/navigation';

export default class SampleAccountCaseCreation extends NavigationMixin(LightningElement) {
    @track value;
    @track showFirstScreen = true;
    @track isSecondScreen = false;
    @track showCaseRecordForm=false;
   @track showAddAddressForm = false;
    getCountryStateCodeMap;
     addresses=[];
     @track radiovalue;
    @track selectedAddress = [];
    @api recordId;
    @track accountId;
     @track newAddress = {
        street: '',
        city: '',
        state: '',
        postalCode: '',
        country: ''
    };

    get options() {
        return [
            { label: 'CTS', value: 'CTS' },
            { label: 'Sales', value: 'Sales' }
        ];
    }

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
    }
    handlerChange(event) {
         this.radiovalue = event.detail.value;
         this.value = this.radiovalue;

    if (this.radiovalue === 'CTS'|| this.radiovalue === 'Sales') {
        this.showFirstScreen = false;
        this.showSecondScreen = true;
    }
    }


    @wire(getAccountAddresses,{sampleId:'$recordId'})
        wiredCallback(result){
            debugger;
            const {data,error}=result;
            console.log('recordId is', this.recordId);

            if(data){
              this.addresses=data.addressList.map((record,index)=>{
                return {
                    Id:index,
                    Address:record
                }
              } );
               this.accountId = data.accountId;
              console.log('this.addresses==>'+this.addresses);
              this.error=null;
            }else if(error){
               console.error('WIRE ERROR:', JSON.stringify(error));
               this.error=error;
               this.addresses=null;
            }
        }
        @wire(getCountryStateCodeMap)
    wiredCountryStateCodes({ data, error }) {
    if (data) {
        debugger;
        this.stateCodeMap = data.state;
        this.countryCodeMap=data.country;
    } else if (error) {
        console.error('Error fetching state codes', error);
    }
}

//  handleAddressChange(event) {
//     const adds=event.target.value;
//         console.log('Selected Address:', adds);
//         this.selectedAddress=adds.split(','); 
//         
//         this.showCaseRecordForm=true;
//     }

handleAddressChange(event) {
    const adds = event.target.value;
    console.log('Selected Address:', adds);

    const parts = adds.split(',').map(part => part.trim());

    let street = '';
    let city = '';
    let state = '';
    let postal = '';
    let country = '';

    if (parts.length >= 5) {
    street = parts.slice(0, parts.length - 4).join(', ');
    city = parts[parts.length - 4];
    state = parts[parts.length - 3];
    postal = parts[parts.length - 2];
    country = parts[parts.length - 1];
}

    this.selectedAddress = [street, city, state, postal, country];
    this.showCaseRecordForm = true;
}

    
     handleNext() {
             debugger;                
             if(this.showCaseRecordForm){
                   const defaultValues = encodeDefaultFieldValues({                  
                 'AccountId': this.accountId,          
                 'Address__Street__s': this.selectedAddress[0]?.replace(/,+$/, '').trim(),
                 'Address__City__s':  this.selectedAddress[1]?.trim(),
                 'Address__StateCode__s':this.selectedAddress[2]?.trim(),
                 'Address__PostalCode__s': this.selectedAddress[3]?.trim(),
                 'Address__Country__s':  this.selectedAddress[4]?.trim(),
                 'Type':'On-Site Sampling',
                 'Service_team__c':this.radiovalue
             });   

                       this[NavigationMixin.Navigate]({
                              type: 'standard__objectPage',
                              attributes: {
                              objectApiName: 'Case',
                              actionName: 'new' },
                              state: {
                              defaultFieldValues: 
                            defaultValues,
                        
                             }});
               }
               else{
                     this.dispatchEvent(
                     new ShowToastEvent({
                     title: 'Error',
                     message: 'Select an Address to continue',
                     variant: 'error',
                     
                 })
             );
               }   
    }

 handleAdd() {
        this.showSecondScreen = false;
        this.showAddAddressForm = true;
    }

    handleInputChange(event) {
        const field = event.target.dataset.id;
        const value = event.target.value;
        console.log(`Field: ${field}, Value: ${value}`);
        // if(field=='country'){
        //  this.newAddress = { ...this.newAddress, [field]:this.countryCodeMap[field]  };

        // }
        if (field) {
            this.newAddress = { ...this.newAddress, [field]: event.target.value };
        }

    }

    handleCancelAdd() {
       this.showAddAddressForm = false;
       this.showFirstScreen = false;
       this.showSecondScreen = false;
       this.resetFields();
        this.dispatchEvent(new CloseActionScreenEvent());
    }
    

    resetFields() {
        this.newAddress = {
            street: '',
            city: '',
            state: '',
            postalCode: '',
            country: ''
        };
    }

    handleSaveAddress() {
        if (!this.newAddress) {
        console.error('newAddress is null or undefined');
        return;
    }
        const { street, city, state, postalCode, country } = this.newAddress;
       console.log('newAddress is'+(JSON.stringify(this.newAddress)));
       //this.addresses=[...this.addresses,street+','+city+','+state+','+postalCode+','+country];
       const curr=street+','+city+','+state+','+postalCode+','+country;

       this.addresses.push({Id:this.addresses.length,Address:curr});    

       console.log('addresses is'+(JSON.stringify(this.addresses)));
        
       this.showSecondScreen = true;
       this.showFirstScreen = false;
       this.showAddAddressForm=false;
          

        if (!street || !city || !state || !postalCode || !country) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Missing Fields',
                    message: 'Please fill all address fields.',
                    variant: 'warning'
                })
            );
            return;
        }
      console.log('Calling :'+(JSON.stringify(this.newAddress)));
      
    }
}