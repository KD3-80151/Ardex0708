import { LightningElement, api, track } from 'lwc';
import getData from '@salesforce/apex/CreatePriceBookEntrys.getData';
import isAdminOrMD from '@salesforce/apex/CreatePriceBookEntrys.isAdminOrMD';


export default class PriceBookEntriesOnProduct extends LightningElement {
    @api recordId;
    @track pricebookEntries = [];
    @track loading = true;

    columns = [
        { label: 'Currency', fieldName: 'CurrencyIsoCode' },
        { label: 'Unit Price', fieldName: 'UnitPrice', type: 'currency' },
        { label: 'MD Approval Threshold', fieldName: 'MD_Approval_Threshold__c', type: 'currency' },
        { label: 'Sales Head Approval Threshold', fieldName: 'Sales_Head_Approval_Threshold__c', type: 'currency' },
        { label: 'Division Head Approval Thr', fieldName: 'Division_Head_Approval_Thr__c', type: 'currency' },
        { label: 'Regional Head Approval Threshold', fieldName: 'Regional_Head_Approval_Threshold__c', type: 'currency' },
        { label: 'PriceBook Name', fieldName: 'pricebookName', type: 'text' }

    ];

    connectedCallback() {
        this.loadPriceBookEntries();
        this.isAdminOrMD();
    }

    handleRefresh(){
        debugger;
        this.loadPriceBookEntries();
        this.isAdminOrMD();
    }

    async loadPriceBookEntries() {
        try {
            const result = await getData({ productId: this.recordId });
              this.pricebookEntries = result.map(entry => ({
            ...entry,
            pricebookName: entry.Pricebook2?.Name
        }));

        console.log('pricebookEntries==>'+this.pricebookEntries);
        } catch (error) {
            console.error('Error fetching data', error);
        } finally {
            this.loading = false;
        }
    }
    async isAdminOrMD(){
        try{
            const result=await isAdminOrMD();
            if(result!=true){
                    this.columns= [
                    { label: 'Currency', fieldName: 'CurrencyIsoCode' },
                    { label: 'Unit Price', fieldName: 'UnitPrice', type: 'currency' },               
                    { label: 'PriceBook Name', fieldName: 'pricebookName', type: 'text' }

                ];
            }
            else{
                this.columns = [
                { label: 'Currency', fieldName: 'CurrencyIsoCode' },
                { label: 'Unit Price', fieldName: 'UnitPrice', type: 'currency' },
                { label: 'MD Approval Threshold', fieldName: 'MD_Approval_Threshold__c', type: 'currency' },
                { label: 'Sales Head Approval Threshold', fieldName: 'Sales_Head_Approval_Threshold__c', type: 'currency' },
                { label: 'Division Head Approval Thr', fieldName: 'Division_Head_Approval_Thr__c', type: 'currency' },
                { label: 'Regional Head Approval Threshold', fieldName: 'Regional_Head_Approval_Threshold__c', type: 'currency' },
                { label: 'PriceBook Name', fieldName: 'pricebookName', type: 'text' }

            ]; 
            }
        }catch(error){
            console.error('Error');
        }finally{
            this.loading=false;
        }
    }
}