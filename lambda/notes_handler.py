import json
import boto3
import uuid
from decimal import Decimal

dynamodb = boto3.resource('dynamodb')
table = dynamodb.Table('notes-table')


def decimal_default(obj):
    if isinstance(obj, Decimal):
        return int(obj)
    raise TypeError


def lambda_handler(event, context):
    method = event['requestContext']['http']['method']
    path_params = event.get('pathParameters') or {}
    note_id = path_params.get('id')

    if method == 'POST':
        return create_note(event)
    elif method == 'GET' and note_id:
        return get_note(note_id)
    elif method == 'GET':
        return list_notes()
    elif method == 'PUT' and note_id:
        return update_note(note_id, event)
    elif method == 'DELETE' and note_id:
        return delete_note(note_id)
    else:
        return response(400, {'error': 'Unsupported route'})


def create_note(event):
    body = json.loads(event['body'])
    note_id = str(uuid.uuid4())
    item = {
        'id': note_id,
        'title': body.get('title', ''),
        'content': body.get('content', '')
    }
    table.put_item(Item=item)
    return response(201, item)


def list_notes():
    result = table.scan()
    return response(200, result.get('Items', []))


def get_note(note_id):
    result = table.get_item(Key={'id': note_id})
    item = result.get('Item')
    if not item:
        return response(404, {'error': 'Note not found'})
    return response(200, item)


def update_note(note_id, event):
    body = json.loads(event['body'])
    result = table.get_item(Key={'id': note_id})
    if not result.get('Item'):
        return response(404, {'error': 'Note not found'})

    table.update_item(
        Key={'id': note_id},
        UpdateExpression='SET title = :t, content = :c',
        ExpressionAttributeValues={
            ':t': body.get('title', ''),
            ':c': body.get('content', '')
        }
    )
    return response(200, {'message': 'Note updated'})


def delete_note(note_id):
    table.delete_item(Key={'id': note_id})
    return response(200, {'message': 'Note deleted'})


def response(status_code, body):
    return {
        'statusCode': status_code,
        'headers': {'Content-Type': 'application/json'},
        'body': json.dumps(body, default=decimal_default)
    }