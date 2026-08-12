import { LightningElement, wire, api } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';

import saveQuoteAsPdf from '@salesforce/apex/ArdexQuotePDFController.saveQuoteAsPdf';
import hasEstimateDocuments from '@salesforce/apex/ArdexQuotePDFController.hasEstimateDocuments';
import FORM_FACTOR from '@salesforce/client/formFactor';


const FIELDS = ['Quote.Estimate_Type__c'];

export default class GenerateQuotePdf extends NavigationMixin(LightningElement) {
  wireRecordId;
  currectRecordId;
  loading = true;
  pdfUrl = '';
  noEstimateType = false;
  estimateType;
  shouldShowModal = false;
  vfName='';
  showSendToCustomer = false;

  get isMobile() {
    return FORM_FACTOR === 'Small';
  }

  get isDesktop() {
    return FORM_FACTOR !== 'Small';
  }

  openPdfMobile() {
      // Open the VF PDF in the top window (works in Salesforce mobile app)
      window.top.location.href = `https://power-speed-75952--dev.sandbox.my.salesforce-sites.com/Visit/${this.vfName}?Id=${this.currectRecordId}`;;
  }

  @wire(CurrentPageReference)
    getPageRef(pageRef) {
        if (!pageRef) {
            return;
        }
 
        const recordId =
            pageRef.state?.recordId ||
            pageRef.attributes?.recordId;
 
        if (recordId && recordId !== this.wireRecordId) {
            this.wireRecordId = recordId;
            this.currectRecordId = recordId;
        }
    }

  @api
  set recordId(value) {
    this.currectRecordId = value;
    console.log('Record Id from parent', this.currectRecordId);
  }
  get recordId() {
    return this.currectRecordId;
  }

  @wire(getRecord, { recordId: '$currectRecordId', fields: FIELDS })
  async wiredQuote({ data, error }) {
    debugger;
    if (data) {
      console.log('Record data', data);
      
      try {
        await hasEstimateDocuments({ quoteId: this.currectRecordId });
      } catch (checkError) {
        this.loading = false;
        this.shouldShowModal = false; 
        this.dispatchEvent(new ShowToastEvent({
          title: 'Error',
          message: checkError?.body?.message || 'Unable to verify quote documents.',
          variant: 'error'
        }));
        setTimeout(() => {
          this.handleCancel();
        }, 1500);
        return;
      }
      
      const type = getFieldValue(data, 'Quote.Estimate_Type__c');
      this.estimateType = type;
      console.log('Quote Type:', type);
      
      if(!type) {
        this.noEstimateType = true;
        this.pdfUrl = '';
        this.loading = false;
        this.shouldShowModal = true; 
        this.dispatchEvent(new ShowToastEvent({
          title: 'Warning',
          message: 'Quote Type is not set. Please set it to generate the PDF.',
          variant: 'warning'
        }));
        return;
      }
      
      this.shouldShowModal = true;
      const vf = (type === 'Supply & Apply') ? 'ArdexQuotationSupplyApply' : 'ArdexQuotation';
      this.vfName = vf;
      this.pdfUrl = `/apex/${vf}?Id=${this.currectRecordId}`;
      this.loading = false;
      
    } else if (error) {
      this.shouldShowModal = true;
      this.pdfUrl = `/apex/ArdexQuotation?Id=${this.currectRecordId}`;
      console.log('pdfUrlss::' + this.pdfUrl);
      this.loading = false;
      this.dispatchEvent(new ShowToastEvent({
        title: 'Warning',
        message: 'Could not read Quote Type; showing Supply-only view.',
        variant: 'warning'
      }));
    }
  }

  get disableActions() {
    return this.loading || this.noEstimateType || !this.currectRecordId;
  }

  handleSave() {
    debugger;
    this.loading = true;
    saveQuoteAsPdf({ batchId: this.currectRecordId })
      .then(result => {
        this.dispatchEvent(new ShowToastEvent({ title: 'Success', message: result, variant: 'success' }));
        this.handleCancel();
      })
      .catch(error => {
        this.dispatchEvent(new ShowToastEvent({
          title: 'Error',
          message: error?.body?.message || 'Failed to save PDF.',
          variant: 'error'
        }));
      })
      .finally(() => { this.loading = false; });
  }

  handleCancel() {
    this.closeQuickAction();
    this[NavigationMixin.Navigate]({
      type: 'standard__recordPage',
      attributes: { recordId: this.currectRecordId, actionName: 'view' }
    });
  }
  closeQuickAction() {
        debugger;
        this.dispatchEvent(
            new CustomEvent('closeaction', {
                bubbles: true,
                composed: true
            })
        );
    }
  handleSendToCustomer() {
    this.showSendToCustomer = true;
  }

  handleBackFromSend() {
    this.showSendToCustomer = false;
  }

  handleSendComplete() {
    this.showSendToCustomer = false;
    this.handleCancel();
  }
}