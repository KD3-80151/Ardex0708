import { LightningElement, api, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import { NavigationMixin } from 'lightning/navigation';
import saveCaseAsPdf from '@salesforce/apex/OnsiteSamplingController.saveCaseAsPdf';
import sendCaseToCustomer from '@salesforce/apex/OnsiteSamplingController.sendCaseToCustomer';
import checkSampleDemoOwnership from '@salesforce/apex/OnsiteSamplingController.checkSampleDemoOwnership';

const FIELDS = [
  'Case.RecordType.Name',
  'Case.Testing_Category__c',
  'Case.Sample_Demo__c'
];

export default class GenerateCaseTypePdf extends NavigationMixin(LightningElement) {
  @api recordId;
  loading = true;
  pdfUrl = '';

  noCaseType = false;
  requiresTestingCategory = false;
  showSendToCustomerButton = false;
  sendingEmail = false;

  @wire(CurrentPageReference)
  getStateParameters(currentPageReference) {
    if (!this.recordId && currentPageReference?.state?.recordId) {
      this.recordId = currentPageReference.state.recordId;
      // console.log('Record Id from URL: ' + this.recordId);
    }
  }

  @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
  wiredCase({ data, error }) {
    this.loading = false;

    if (error) {
      this.noCaseType = true;
      this.requiresTestingCategory = false;
      this.pdfUrl = '';
      this.showSendToCustomerButton = false;
      this.dispatchEvent(
        new ShowToastEvent({
          title: 'Warning',
          message: 'Could not read Case details. Please set Record Type (and Testing Category for On-site Testing).',
          variant: 'warning'
        })
      );
      return;
    }

    if (data) {
      const rtName = getFieldValue(data, 'Case.RecordType.Name');
      const testingCat = getFieldValue(data, 'Case.Testing_Category__c');
      const sampleDemoId = getFieldValue(data, 'Case.Sample_Demo__c');

      // Validate routing inputs
      if (!rtName) {
        this.noCaseType = true;
        this.requiresTestingCategory = false;
        this.pdfUrl = '';
        this.showSendToCustomerButton = false;
        return;
      }

      if (rtName === 'On-site Testing' && !testingCat) {
        this.noCaseType = true;
        this.requiresTestingCategory = true;
        this.pdfUrl = '';
        this.showSendToCustomerButton = false;
        return;
      }

      // All good → route to VF
      const page = this.pageFor(rtName, testingCat);
      this.pdfUrl = `/apex/${page}?id=${this.recordId}`;
      this.noCaseType = false;
      this.requiresTestingCategory = false;

      // Check if Send to Customer button should be visible
      if (sampleDemoId) {
        this.checkOwnership();
      } else {
        this.showSendToCustomerButton = false;
      }
      return;
    }
  }

  async checkOwnership() {
    try {
      const isOwner = await checkSampleDemoOwnership({ caseId: this.recordId });
      console.log('checkOwnership result:', isOwner);
      this.showSendToCustomerButton = isOwner;
    } catch (error) {
      console.error('Error checking ownership:', error);
      this.showSendToCustomerButton = false;
    }
  }

  pageFor(rtName, testingCat) {
    if (rtName === 'On-site Training') return 'OnsiteTraining';
    if (rtName === 'Complaint Handling') return 'ComplaintHandling';
    if (rtName === 'Project Supervision') return 'ProjectSupervision';
    if (rtName === 'On-site Testing') {
      if (testingCat === 'Pull Out Test') return 'OnsitePullout';
      if (testingCat === 'ESD') return 'OnsiteESD';
      return ''; // force noCaseType path if somehow called without a valid cat
    }
    return 'OnsiteSampling';
  }

  get disableActions() {
    return this.loading || this.noCaseType || !this.recordId;
  }

  get disableSendToCustomer() {
    return this.sendingEmail || this.noCaseType || !this.recordId;
  }

  handleSave() {
    this.loading = true;
    saveCaseAsPdf({ caseId: this.recordId })
      .then(msg => {
        this.dispatchEvent(new ShowToastEvent({ title: 'Success', message: msg, variant: 'success' }));
        this.handleCancel();
      })
      .catch(e => {
        this.dispatchEvent(new ShowToastEvent({
          title: 'Error',
          message: e?.body?.message || 'Failed to save PDF.',
          variant: 'error'
        }));
      })
      .finally(() => { this.loading = false; });
  }

  handleCancel() {
    this[NavigationMixin.Navigate]({
      type: 'standard__recordPage',
      attributes: { recordId: this.recordId, actionName: 'view' }
    });
  }

  async handleSendToCustomer() {
    this.sendingEmail = true;
    try {
      const result = await sendCaseToCustomer({ caseId: this.recordId });
      this.dispatchEvent(new ShowToastEvent({
        title: 'Email sent',
        message: result,
        variant: 'success'
      }));
    } catch (error) {
      this.dispatchEvent(new ShowToastEvent({
        title: 'Error sending email',
        message: error?.body?.message || 'Failed to send the case email.',
        variant: 'error'
      }));
    } finally {
      this.sendingEmail = false;
    }
  }
}